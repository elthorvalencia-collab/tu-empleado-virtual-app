-- Tu Empleado Virtual v1.5 — CÓDIGOS DE REGALO 🎁
-- © 2026 Héctor Valencia.
--
-- Migración ADITIVA e IDEMPOTENTE sobre el servidor ya conectado
-- (Supabase compartido `consentidogs`, tablas empleado_*).
-- NO borra datos, NO toca el PIN de dueño ya reclamado, NO toca tablas de
-- ConsentiDogs ni de otras apps. Se puede correr de nuevo sin duplicar nada.
-- Los códigos de activación viejos HV-XXXX-XXXX siguen funcionando igual.
--
-- Qué agrega:
--   * empleado_codigos: tipo (activacion/regalo), plan, duracion_dias
--     (null = sin vencimiento), usos_max, usos_hechos, apagado, vence_en.
--   * empleado_codigos_canjes: un renglón por (código, negocio); el mismo
--     negocio nunca consume dos usos del mismo código.
--   * empleado_negocios: pase_permanente + plan_regalo.
--   * RPC nuevas: empleado_generar_regalo, empleado_canjear_regalo,
--     empleado_apagar_codigo.
--   * RPC actualizadas: empleado_activar_con_codigo (respeta apagado /
--     vencido / usos y registra canje), empleado_estado_negocio y
--     empleado_panel (devuelven los datos de regalo).

-- ---------------------------------------------------------------------------
-- Columnas nuevas (aditivas)
-- ---------------------------------------------------------------------------
alter table public.empleado_negocios
  add column if not exists pase_permanente boolean not null default false,
  add column if not exists plan_regalo text not null default ''
    check (plan_regalo in ('', 'mensual', 'anual', 'completo'));

alter table public.empleado_codigos
  add column if not exists tipo text not null default 'activacion'
    check (tipo in ('activacion', 'regalo')),
  add column if not exists plan text not null default ''
    check (plan in ('', 'mensual', 'anual', 'completo')),
  add column if not exists duracion_dias integer
    check (duracion_dias is null or duracion_dias between 1 and 3650),
  add column if not exists usos_max integer not null default 1
    check (usos_max between 1 and 100),
  add column if not exists usos_hechos integer not null default 0
    check (usos_hechos >= 0),
  add column if not exists apagado boolean not null default false,
  add column if not exists vence_en timestamptz;

-- Relleno honesto de los códigos viejos: 1 uso, ya hecho si estaba usado.
update public.empleado_codigos
   set usos_hechos = case when usado then greatest(usos_hechos, 1)
                          else usos_hechos end
 where tipo = 'activacion';

-- Canjes: la llave primaria (codigo, negocio) es el candado anti-reuso.
create table if not exists public.empleado_codigos_canjes (
  codigo  text not null references public.empleado_codigos (codigo)
            on delete cascade,
  negocio text not null references public.empleado_negocios (id)
            on delete cascade,
  creado  timestamptz not null default now(),
  primary key (codigo, negocio)
);
create index if not exists empleado_canjes_negocio_idx
  on public.empleado_codigos_canjes (negocio, creado desc);
alter table public.empleado_codigos_canjes enable row level security;
revoke all on public.empleado_codigos_canjes
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Generar código de regalo 🎁 (solo el dueño, con su PIN)
--   p_plan: mensual | anual | completo
--   p_duracion_dias: 30 | 180 | 365 | null/0 = sin vencimiento (permanente)
--   p_usos: 1 a 100 negocios distintos
--   p_vigencia_dias: días para poder canjearlo; null/0 = el código no vence
-- ---------------------------------------------------------------------------
create or replace function public.empleado_generar_regalo(
  p_pin_hash text, p_plan text, p_duracion_dias int, p_usos int,
  p_nota text, p_vigencia_dias int)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_plan text := lower(btrim(coalesce(p_plan, '')));
  v_duracion int := nullif(coalesce(p_duracion_dias, 0), 0);
  v_usos int := coalesce(p_usos, 1);
  v_vigencia int := nullif(coalesce(p_vigencia_dias, 0), 0);
  v_alfabeto constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_codigo text;
  v_i int;
  v_intento int := 0;
  v_vence timestamptz;
begin
  if not public.empleado_es_dueno(p_pin_hash) then
    return jsonb_build_object('ok', false, 'codigo', null,
      'mensaje', 'PIN de dueño incorrecto.');
  end if;
  if v_plan not in ('mensual', 'anual', 'completo') then
    return jsonb_build_object('ok', false, 'codigo', null,
      'mensaje', 'Elige un plan válido: mensual, anual o completo.');
  end if;
  if v_duracion is not null and v_duracion not in (30, 180, 365) then
    return jsonb_build_object('ok', false, 'codigo', null,
      'mensaje', 'Duración válida: 30 días, 6 meses, 1 año o sin vencimiento.');
  end if;
  if v_usos < 1 or v_usos > 100 then
    return jsonb_build_object('ok', false, 'codigo', null,
      'mensaje', 'Los usos deben ser de 1 a 100.');
  end if;
  if v_vigencia is not null and (v_vigencia < 1 or v_vigencia > 3650) then
    return jsonb_build_object('ok', false, 'codigo', null,
      'mensaje', 'La vigencia del código debe ser de 1 a 3650 días, o sin vencimiento.');
  end if;
  v_vence := case when v_vigencia is null then null
                  else now() + make_interval(days => v_vigencia) end;
  loop
    v_intento := v_intento + 1;
    v_codigo := 'HV-';
    for v_i in 1..4 loop
      v_codigo := v_codigo || substr(v_alfabeto,
        1 + floor(random() * char_length(v_alfabeto))::int, 1);
    end loop;
    v_codigo := v_codigo || '-';
    for v_i in 1..4 loop
      v_codigo := v_codigo || substr(v_alfabeto,
        1 + floor(random() * char_length(v_alfabeto))::int, 1);
    end loop;
    exit when not exists (select 1 from public.empleado_codigos
                          where codigo = v_codigo);
    if v_intento > 50 then
      return jsonb_build_object('ok', false, 'codigo', null,
        'mensaje', 'No se pudo generar el código, intenta de nuevo.');
    end if;
  end loop;
  insert into public.empleado_codigos
    (codigo, meses, nota, tipo, plan, duracion_dias, usos_max, vence_en)
  values (v_codigo,
          case when v_duracion is null then 12
               else greatest(1, round(v_duracion / 30.0)::int) end,
          left(btrim(coalesce(p_nota, '')), 200),
          'regalo', v_plan, v_duracion, v_usos, v_vence);
  return jsonb_build_object('ok', true, 'codigo', v_codigo,
    'plan', v_plan, 'duracion_dias', v_duracion,
    'usos_max', v_usos, 'vence_en', v_vence);
end;
$$;

-- ---------------------------------------------------------------------------
-- Canjear código de regalo 🎁 (gratis, sin pago)
-- Atómico: se bloquea el renglón del código; el mismo negocio no consume
-- dos veces; nunca se pasan los usos máximos aunque canjeen a la vez.
-- ---------------------------------------------------------------------------
create or replace function public.empleado_canjear_regalo(
  p_id text, p_codigo text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_cod public.empleado_codigos%rowtype;
  v_neg public.empleado_negocios%rowtype;
  v_nuevo timestamptz;
  v_insertado int;
  v_permanente boolean;
begin
  select * into v_cod from public.empleado_codigos
   where codigo = upper(btrim(coalesce(p_codigo, '')))
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'motivo', 'invalido',
      'mensaje', 'Ese código de regalo no es válido. Revisa que esté bien escrito.');
  end if;
  if v_cod.tipo <> 'regalo' then
    return jsonb_build_object('ok', false, 'motivo', 'activacion',
      'mensaje', 'Ese es un código de activación, no de regalo. Mételo en «Mi negocio» → Activar con código.');
  end if;

  select * into v_neg from public.empleado_negocios where id = v_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'motivo', 'sin_registro',
      'mensaje', 'Primero registra tu negocio gratis en la app y luego canjea tu código de regalo.');
  end if;

  -- Ya lo canjeó este mismo negocio: ok, sin consumir otro uso.
  if exists (select 1 from public.empleado_codigos_canjes
              where codigo = v_cod.codigo and negocio = v_id) then
    return jsonb_build_object('ok', true, 'ya_canjeado', true,
      'activo_hasta', v_neg.activo_hasta,
      'pase_permanente', v_neg.pase_permanente,
      'plan', v_cod.plan, 'duracion_dias', v_cod.duracion_dias,
      'usos_restantes', greatest(0, v_cod.usos_max - v_cod.usos_hechos),
      'mensaje', 'Ese código de regalo ya estaba activado en tu negocio. No se gastó otro uso.');
  end if;
  if v_cod.apagado then
    return jsonb_build_object('ok', false, 'motivo', 'apagado',
      'mensaje', 'Ese código de regalo está apagado. Pídele a Héctor que lo reactive o te mande otro.');
  end if;
  if v_cod.vence_en is not null and v_cod.vence_en <= now() then
    return jsonb_build_object('ok', false, 'motivo', 'vencido',
      'mensaje', 'Ese código de regalo ya venció y no se puede canjear. Pídele a Héctor uno nuevo.');
  end if;
  if v_cod.usos_hechos >= v_cod.usos_max then
    return jsonb_build_object('ok', false, 'motivo', 'sin_usos',
      'mensaje', 'Ese código de regalo ya se usó todas sus veces. Pídele a Héctor uno nuevo.');
  end if;

  insert into public.empleado_codigos_canjes (codigo, negocio)
  values (v_cod.codigo, v_id)
  on conflict (codigo, negocio) do nothing;
  get diagnostics v_insertado = row_count;
  if v_insertado = 0 then
    return jsonb_build_object('ok', true, 'ya_canjeado', true,
      'activo_hasta', v_neg.activo_hasta,
      'pase_permanente', v_neg.pase_permanente,
      'plan', v_cod.plan, 'duracion_dias', v_cod.duracion_dias,
      'usos_restantes', greatest(0, v_cod.usos_max - v_cod.usos_hechos),
      'mensaje', 'Ese código de regalo ya estaba activado en tu negocio. No se gastó otro uso.');
  end if;

  update public.empleado_codigos
     set usos_hechos = usos_hechos + 1,
         usado = (usos_hechos + 1 >= usos_max),
         negocio = coalesce(negocio, v_id),
         usado_en = coalesce(usado_en, now())
   where codigo = v_cod.codigo
  returning * into v_cod;

  v_permanente := v_neg.pase_permanente or v_cod.duracion_dias is null;
  if v_cod.duracion_dias is null then
    v_nuevo := greatest(coalesce(v_neg.activo_hasta, now()),
                        timestamptz '2099-12-31 23:59:59+00');
  elsif v_neg.pase_permanente then
    v_nuevo := v_neg.activo_hasta;
  else
    v_nuevo := greatest(now(), coalesce(v_neg.activo_hasta, now()))
               + make_interval(days => v_cod.duracion_dias);
  end if;
  update public.empleado_negocios set
    activo_hasta = v_nuevo,
    pase_permanente = v_permanente,
    plan_regalo = v_cod.plan,
    plan = 'regalo_' || v_cod.plan,
    pausado = false,
    ultimo_uso = now()
  where id = v_id;

  return jsonb_build_object('ok', true, 'ya_canjeado', false,
    'activo_hasta', v_nuevo,
    'pase_permanente', v_permanente,
    'plan', v_cod.plan, 'duracion_dias', v_cod.duracion_dias,
    'usos_restantes', greatest(0, v_cod.usos_max - v_cod.usos_hechos),
    'mensaje', case when v_cod.duracion_dias is null
      then '🎁 ¡Listo! Tu pase de regalo es permanente, sin vencimiento. No pagas nada.'
      else '🎁 ¡Listo! Tu regalo quedó activo por ' || v_cod.duracion_dias ||
           ' días, sin pagar nada.' end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Apagar / reactivar cualquier código (solo el dueño)
-- ---------------------------------------------------------------------------
create or replace function public.empleado_apagar_codigo(
  p_pin_hash text, p_codigo text, p_apagado boolean)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_cod public.empleado_codigos%rowtype;
begin
  if not public.empleado_es_dueno(p_pin_hash) then
    return jsonb_build_object('ok', false, 'mensaje', 'PIN de dueño incorrecto.');
  end if;
  update public.empleado_codigos
     set apagado = coalesce(p_apagado, true)
   where codigo = upper(btrim(coalesce(p_codigo, '')))
  returning * into v_cod;
  if not found then
    return jsonb_build_object('ok', false, 'mensaje', 'Ese código no existe.');
  end if;
  return jsonb_build_object('ok', true, 'codigo', v_cod.codigo,
    'apagado', v_cod.apagado,
    'mensaje', case when v_cod.apagado
      then '🔒 Código apagado: ya nadie lo puede canjear.'
      else '✅ Código reactivado: ya se puede canjear otra vez.' end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Activación de siempre, actualizada: respeta apagado/vencido/usos,
-- registra el canje y manda los códigos de regalo a su función.
-- Los códigos viejos de 1 uso se comportan igual que antes.
-- ---------------------------------------------------------------------------
create or replace function public.empleado_activar_con_codigo(
  p_id text, p_codigo text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_cod public.empleado_codigos%rowtype;
  v_neg public.empleado_negocios%rowtype;
  v_nuevo timestamptz;
  v_insertado int;
begin
  select * into v_cod from public.empleado_codigos
   where codigo = upper(btrim(coalesce(p_codigo, '')))
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Ese código no es válido. Revisa que esté bien escrito.');
  end if;
  if v_cod.tipo = 'regalo' then
    return public.empleado_canjear_regalo(p_id, p_codigo);
  end if;

  select * into v_neg from public.empleado_negocios where id = v_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Primero registra tu negocio en la app y luego mete tu código.');
  end if;

  if exists (select 1 from public.empleado_codigos_canjes
              where codigo = v_cod.codigo and negocio = v_id)
     or (v_cod.usado and v_cod.negocio = v_id) then
    return jsonb_build_object('ok', true, 'activo_hasta', v_neg.activo_hasta,
      'mensaje', 'Ese código ya estaba activado en tu negocio.');
  end if;
  if v_cod.apagado then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Ese código está apagado. Pídele a Héctor que lo reactive o te dé otro.');
  end if;
  if v_cod.vence_en is not null and v_cod.vence_en <= now() then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Ese código ya venció. Pídele a Héctor uno nuevo.');
  end if;
  if v_cod.usado or v_cod.usos_hechos >= v_cod.usos_max then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Ese código ya fue usado por otro negocio. Cada código es único.');
  end if;

  insert into public.empleado_codigos_canjes (codigo, negocio)
  values (v_cod.codigo, v_id)
  on conflict (codigo, negocio) do nothing;
  get diagnostics v_insertado = row_count;
  if v_insertado = 0 then
    return jsonb_build_object('ok', true, 'activo_hasta', v_neg.activo_hasta,
      'mensaje', 'Ese código ya estaba activado en tu negocio.');
  end if;

  v_nuevo := greatest(now(), coalesce(v_neg.activo_hasta, now()))
             + make_interval(months => v_cod.meses);
  update public.empleado_negocios set
    activo_hasta = v_nuevo,
    plan = case when v_cod.meses >= 12 then 'anual' else 'mensual' end,
    ultimo_uso = now()
  where id = v_id;
  update public.empleado_codigos set
    usos_hechos = usos_hechos + 1,
    usado = (usos_hechos + 1 >= usos_max),
    negocio = coalesce(negocio, v_id),
    usado_en = coalesce(usado_en, now())
  where codigo = v_cod.codigo;

  return jsonb_build_object('ok', true, 'activo_hasta', v_nuevo,
    'mensaje', '¡Listo! Tu empleado quedó activo por ' || v_cod.meses ||
               case when v_cod.meses = 1 then ' mes.' else ' meses.' end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Estado del negocio, actualizado: incluye pase permanente de regalo.
-- ---------------------------------------------------------------------------
create or replace function public.empleado_estado_negocio(p_id text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_neg public.empleado_negocios%rowtype;
begin
  update public.empleado_negocios set ultimo_uso = now()
   where id = btrim(coalesce(p_id, ''))
  returning * into v_neg;
  if not found then
    return jsonb_build_object('existe', false, 'estado', 'basico',
      'prueba_hasta', null, 'activo_hasta', null, 'plan', null,
      'pase_permanente', false, 'plan_regalo', '',
      'codigo_referido', null);
  end if;
  return jsonb_build_object('existe', true,
    'estado', public.empleado_estado_calc(
      v_neg.pausado, v_neg.activo_hasta, v_neg.prueba_hasta),
    'prueba_hasta', v_neg.prueba_hasta,
    'activo_hasta', v_neg.activo_hasta,
    'plan', v_neg.plan,
    'pase_permanente', v_neg.pase_permanente,
    'plan_regalo', v_neg.plan_regalo,
    'codigo_referido', v_neg.codigo_referido);
end;
$$;

-- ---------------------------------------------------------------------------
-- Panel de Héctor, actualizado: códigos con plan/duración/usos/estado/nota
-- y negocios con pase permanente. Mismo contrato de antes, solo agrega.
-- ---------------------------------------------------------------------------
create or replace function public.empleado_panel(p_pin_hash text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
begin
  if not public.empleado_es_dueno(p_pin_hash) then
    return jsonb_build_object('ok', false);
  end if;
  return jsonb_build_object(
    'ok', true,
    'negocios', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'nombre', n.nombre, 'giro', n.giro,
        'whatsapp', n.whatsapp, 'correo', n.correo, 'ciudad', n.ciudad,
        'estado', public.empleado_estado_calc(
          n.pausado, n.activo_hasta, n.prueba_hasta),
        'prueba_hasta', n.prueba_hasta, 'activo_hasta', n.activo_hasta,
        'pase_permanente', n.pase_permanente, 'plan_regalo', n.plan_regalo,
        'saldo_creditos', n.saldo_creditos,
        'creado', n.creado, 'ultimo_uso', n.ultimo_uso)
        order by n.creado desc)
      from (select * from public.empleado_negocios
            order by creado desc limit 500) n), '[]'::jsonb),
    'totales', jsonb_build_object(
      'registrados', (select count(*) from public.empleado_negocios),
      'activos', (select count(*) from public.empleado_negocios
                  where not pausado and activo_hasta > now()),
      'prueba', (select count(*) from public.empleado_negocios
                 where not pausado and prueba_hasta > now()
                   and (activo_hasta is null or activo_hasta <= now())),
      'vencidos', (select count(*) from public.empleado_negocios
                   where not pausado
                     and (activo_hasta is null or activo_hasta <= now())
                     and (prueba_hasta is null or prueba_hasta <= now())),
      'ingreso_mes', (select coalesce(sum(monto), 0) from public.empleado_pagos
                      where creado >= date_trunc('month', now())),
      'creditos_vendidos_mes', (select coalesce(sum(monto_pagado), 0)
                      from public.empleado_creditos_movimientos
                      where tipo = 'compra'
                        and creado >= date_trunc('month', now())),
      'descargas', (select coalesce(total, 0) from public.empleado_descargas
                    where id = 1)),
    'vencen_semana', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'nombre', n.nombre, 'giro', n.giro,
        'whatsapp', n.whatsapp, 'correo', n.correo, 'ciudad', n.ciudad,
        'estado', public.empleado_estado_calc(
          n.pausado, n.activo_hasta, n.prueba_hasta),
        'prueba_hasta', n.prueba_hasta, 'activo_hasta', n.activo_hasta,
        'pase_permanente', n.pase_permanente, 'plan_regalo', n.plan_regalo,
        'saldo_creditos', n.saldo_creditos,
        'creado', n.creado, 'ultimo_uso', n.ultimo_uso)
        order by least(coalesce(n.activo_hasta, 'infinity'::timestamptz),
                       coalesce(n.prueba_hasta, 'infinity'::timestamptz)))
      from public.empleado_negocios n
      where not n.pausado and not n.pase_permanente
        and ((n.activo_hasta > now()
              and n.activo_hasta <= now() + interval '7 days')
          or ((n.activo_hasta is null or n.activo_hasta <= now())
              and n.prueba_hasta > now()
              and n.prueba_hasta <= now() + interval '7 days'))),
      '[]'::jsonb),
    'codigos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'codigo', c.codigo, 'meses', c.meses, 'usado', c.usado,
        'negocio', c.negocio, 'creado', c.creado,
        'tipo', c.tipo, 'plan', c.plan, 'duracion_dias', c.duracion_dias,
        'usos_max', c.usos_max, 'usos_hechos', c.usos_hechos,
        'apagado', c.apagado, 'vence_en', c.vence_en, 'nota', c.nota)
        order by c.creado desc)
      from (select * from public.empleado_codigos
            order by creado desc limit 200) c), '[]'::jsonb));
end;
$$;

-- ---------------------------------------------------------------------------
-- Permisos: solo execute de las RPC del contrato para anon.
-- ---------------------------------------------------------------------------
revoke all on function public.empleado_generar_regalo(text, text, int, int, text, int)
  from public, authenticated;
revoke all on function public.empleado_canjear_regalo(text, text)
  from public, authenticated;
revoke all on function public.empleado_apagar_codigo(text, text, boolean)
  from public, authenticated;
grant execute on function public.empleado_generar_regalo(text, text, int, int, text, int)
  to anon;
grant execute on function public.empleado_canjear_regalo(text, text) to anon;
grant execute on function public.empleado_apagar_codigo(text, text, boolean)
  to anon;
