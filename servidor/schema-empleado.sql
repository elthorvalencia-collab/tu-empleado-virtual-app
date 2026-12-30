-- Tu Empleado Virtual v1.0 — servidor (registro, prueba, activación y panel)
-- © 2026 Héctor Valencia.
--
-- CÓMO APLICARLO: Supabase > proyecto compartido `consentidogs` >
-- SQL Editor > New query > pegar este archivo completo > Run.
-- Es idempotente: se puede correr de nuevo sin borrar datos ni duplicar nada.
-- NO toca tablas de ConsentiDogs ni de otras apps: todo lleva prefijo empleado_.
--
-- Seguridad (mismo patrón de Taller de Inventos IA y Robots):
--   * Ninguna tabla tiene lectura/escritura pública (RLS activado, sin
--     políticas y con revoke a anon/authenticated).
--   * Todo pasa por funciones security definer con search_path fijo.
--   * La cuenta de dueño se reclama UNA sola vez; en cuanto Héctor crea su
--     PIN, el registro de dueño se cierra para siempre.
--   * El cliente manda el hash SHA-256 del PIN con sal de la app (nunca el
--     PIN en texto plano) y el servidor lo guarda además con bcrypt
--     (pgcrypto). Nota: en Supabase pgcrypto vive en el esquema extensions;
--     por eso las funciones usan search_path = public, extensions.
--   * La llave pública (publishable) de la app solo puede ejecutar las
--     funciones del contrato; no puede leer ninguna tabla directo.
--
-- Modelo de negocio: descarga e instalación gratis, prueba completa de
-- 7 días, y el uso completo de cada negocio se activa solo con permiso de
-- Héctor después del pago (desde su panel 👑 o con un código único
-- HV-XXXX-XXXX). SIN cobro de instalación/configuración.
-- Precios por defecto: mes $99, anual $990 MXN por negocio.
-- Créditos extra OPCIONALES (50 por $49, 150 por $99 MXN): solo para extras
-- (mensajes automáticos con WhatsApp oficial cuando se conecte, cotizaciones
-- premium, sucursal/empleado extra, anuncios a clientes), nunca para lo
-- básico incluido en la mensualidad. Héctor tiene pase libre: créditos
-- ilimitados para él, sin cobro.
-- Cobro «por confirmar» hasta que Héctor capture sus datos en su panel.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- Tablas
-- ---------------------------------------------------------------------------

-- Dueño único (Héctor). Una sola fila, id = 1.
create table if not exists public.empleado_admin (
  id       integer primary key check (id = 1),
  pin_hash text not null,
  creado   timestamptz not null default now()
);

-- Configuración pública y precios (los edita solo el dueño desde su panel).
create table if not exists public.empleado_config (
  id                 integer primary key check (id = 1),
  anuncio            text not null default '' check (char_length(anuncio) <= 300),
  precio_mes         integer not null default 99  check (precio_mes between 0 and 100000),
  precio_anual       integer not null default 990 check (precio_anual between 0 and 100000),
  precio_creditos_50  integer not null default 49 check (precio_creditos_50 between 0 and 100000),
  precio_creditos_150 integer not null default 99 check (precio_creditos_150 between 0 and 100000),
  enlace_pago        text not null default '' check (char_length(enlace_pago) <= 500),
  transferencia      text not null default 'por confirmar' check (char_length(transferencia) <= 500),
  prueba_dias        integer not null default 7 check (prueba_dias between 0 and 90),
  actualizado        timestamptz not null default now()
);
insert into public.empleado_config (id) values (1) on conflict (id) do nothing;
-- Migración segura si la tabla ya existía con el modelo anterior:
-- entran los precios de créditos y sale cualquier cobro de instalación.
alter table public.empleado_config
  add column if not exists precio_creditos_50 integer not null default 49
    check (precio_creditos_50 between 0 and 100000),
  add column if not exists precio_creditos_150 integer not null default 99
    check (precio_creditos_150 between 0 and 100000);
alter table public.empleado_config
  drop column if exists precio_instalacion;

-- Negocios registrados. El id lo genera la app en el celular del negocio
-- (identificador anónimo del aparato/instalación); aquí solo llegan los
-- datos que el propio negocio escribe al registrarse. Nada de espiar el
-- celular: sin ubicación, sin contactos, sin contenido de sus mensajes.
create table if not exists public.empleado_negocios (
  id                   text primary key check (char_length(id) between 4 and 100),
  nombre               text not null default '' check (char_length(nombre) <= 120),
  giro                 text not null default '' check (char_length(giro) <= 60),
  whatsapp             text not null default '' check (char_length(whatsapp) <= 30),
  correo               text not null default '' check (char_length(correo) <= 120),
  ciudad               text not null default '' check (char_length(ciudad) <= 80),
  codigo_referido      text not null unique check (char_length(codigo_referido) <= 30),
  referido_por         text check (referido_por is null or char_length(referido_por) <= 30),
  descuento_disponible boolean not null default false,
  saldo_creditos       integer not null default 0 check (saldo_creditos >= 0),
  pausado              boolean not null default false,
  plan                 text not null default 'prueba' check (char_length(plan) <= 30),
  prueba_hasta         timestamptz,
  activo_hasta         timestamptz,
  creado               timestamptz not null default now(),
  ultimo_uso           timestamptz not null default now()
);

-- Códigos de activación únicos que genera Héctor (HV-XXXX-XXXX).
-- Cada código sirve para un solo negocio; si el mismo negocio lo vuelve a
-- meter, responde ok sin sumar meses otra vez (idempotente).
create table if not exists public.empleado_codigos (
  codigo   text primary key check (char_length(codigo) <= 30),
  meses    integer not null default 1 check (meses between 1 and 36),
  nota     text not null default '' check (char_length(nota) <= 200),
  usado    boolean not null default false,
  negocio  text references public.empleado_negocios (id) on delete set null,
  creado   timestamptz not null default now(),
  usado_en timestamptz
);

-- Pagos que Héctor registra desde su panel (para su corte e ingreso del mes).
create table if not exists public.empleado_pagos (
  id      bigint generated always as identity primary key,
  negocio text references public.empleado_negocios (id) on delete set null,
  monto   integer not null check (monto between 0 and 1000000),
  meses   integer not null default 0 check (meses between 0 and 36),
  nota    text not null default '' check (char_length(nota) <= 200),
  creado  timestamptz not null default now()
);

-- Referidos: cada negocio referido cuenta una sola vez (unique en referido).
-- premiado = ese referido le dio al referidor su descuento de un mes
-- (tope: 5 referidos premiados por mes por referidor).
create table if not exists public.empleado_referidos (
  id        bigint generated always as identity primary key,
  referidor text not null references public.empleado_negocios (id) on delete cascade,
  referido  text not null unique references public.empleado_negocios (id) on delete cascade,
  premiado  boolean not null default false,
  creado    timestamptz not null default now(),
  check (referidor <> referido)
);

-- Contador anónimo de descargas (solo un número, sin datos personales).
create table if not exists public.empleado_descargas (
  id          integer primary key check (id = 1),
  total       bigint not null default 0 check (total >= 0),
  actualizado timestamptz not null default now()
);
insert into public.empleado_descargas (id) values (1) on conflict (id) do nothing;

-- Respaldo en la nube de cada negocio (lo que la app sincroniza).
-- Límite de tamaño ~500 KB por negocio, validado en la función.
create table if not exists public.empleado_respaldos (
  negocio     text primary key references public.empleado_negocios (id) on delete cascade,
  datos       jsonb not null,
  actualizado timestamptz not null default now()
);

-- Saldo de créditos extra por negocio (columna en empleado_negocios) y su
-- historial completo. cantidad siempre positiva; el tipo dice la dirección:
-- compra/ajuste suman, gasto resta. saldo_resultante = saldo tras el
-- movimiento. Los créditos son solo para extras, nunca para lo básico.
alter table public.empleado_negocios
  add column if not exists saldo_creditos integer not null default 0
    check (saldo_creditos >= 0);
create table if not exists public.empleado_creditos_movimientos (
  id               bigint generated always as identity primary key,
  negocio_id       text not null references public.empleado_negocios (id) on delete cascade,
  tipo             text not null check (tipo in ('compra', 'gasto', 'ajuste')),
  cantidad         integer not null check (cantidad > 0),
  saldo_resultante integer not null check (saldo_resultante >= 0),
  concepto         text not null default '' check (char_length(concepto) <= 200),
  monto_pagado     integer not null default 0 check (monto_pagado between 0 and 1000000),
  creado           timestamptz not null default now()
);

create index if not exists empleado_negocios_creado_idx
  on public.empleado_negocios (creado desc);
create index if not exists empleado_pagos_creado_idx
  on public.empleado_pagos (creado desc);
create index if not exists empleado_referidos_referidor_idx
  on public.empleado_referidos (referidor, creado desc);
create index if not exists empleado_codigos_creado_idx
  on public.empleado_codigos (creado desc);
create index if not exists empleado_creditos_negocio_idx
  on public.empleado_creditos_movimientos (negocio_id, creado desc);

-- RLS activado y sin políticas: nadie lee ni escribe directo.
alter table public.empleado_admin     enable row level security;
alter table public.empleado_config    enable row level security;
alter table public.empleado_negocios  enable row level security;
alter table public.empleado_codigos   enable row level security;
alter table public.empleado_pagos     enable row level security;
alter table public.empleado_referidos enable row level security;
alter table public.empleado_descargas enable row level security;
alter table public.empleado_respaldos enable row level security;
alter table public.empleado_creditos_movimientos enable row level security;
revoke all on public.empleado_admin, public.empleado_config,
  public.empleado_negocios, public.empleado_codigos, public.empleado_pagos,
  public.empleado_referidos, public.empleado_descargas,
  public.empleado_respaldos, public.empleado_creditos_movimientos
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Ayudante interno: estado calculado de un negocio.
-- pausado (lo pausó Héctor) > activo (pagado) > prueba > basico (vencido).
-- No se le da execute a nadie: solo lo usan las funciones de abajo, que
-- corren como dueño de la base (security definer).
-- ---------------------------------------------------------------------------
create or replace function public.empleado_estado_calc(
  p_pausado boolean, p_activo_hasta timestamptz, p_prueba_hasta timestamptz)
returns text language sql stable
set search_path = public, extensions as $$
  select case
    when coalesce(p_pausado, false) then 'pausado'
    when p_activo_hasta is not null and p_activo_hasta > now() then 'activo'
    when p_prueba_hasta is not null and p_prueba_hasta > now() then 'prueba'
    else 'basico'
  end;
$$;
revoke all on function public.empleado_estado_calc(boolean, timestamptz, timestamptz)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Dueño (panel 👑 de Héctor)
-- ---------------------------------------------------------------------------

-- ¿Ya hay dueño reclamado? La app lo usa para mostrar «crea tu PIN» solo la
-- primera vez.
create or replace function public.empleado_estado_dueno()
returns boolean language sql security definer
set search_path = public, extensions as $$
  select exists (select 1 from public.empleado_admin where id = 1);
$$;

-- Reclamar la cuenta de dueño. Una sola vez: si ya hay dueño, devuelve false.
-- p_pin_hash debe ser el SHA-256 en hex (64 caracteres) que manda la app.
create or replace function public.empleado_reclamar_dueno(p_pin_hash text)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
begin
  if p_pin_hash is null or p_pin_hash !~ '^[0-9a-f]{64}$' then return false; end if;
  if exists (select 1 from public.empleado_admin where id = 1) then return false; end if;
  insert into public.empleado_admin (id, pin_hash)
  values (1, crypt(p_pin_hash, gen_salt('bf')))
  on conflict (id) do nothing;
  return exists (select 1 from public.empleado_admin
                 where id = 1 and pin_hash = crypt(p_pin_hash, pin_hash));
end;
$$;

create or replace function public.empleado_es_dueno(p_pin_hash text)
returns boolean language sql security definer
set search_path = public, extensions as $$
  select p_pin_hash is not null and exists (
    select 1 from public.empleado_admin
    where id = 1 and pin_hash = crypt(p_pin_hash, pin_hash));
$$;

create or replace function public.empleado_cambiar_pin(p_pin_hash text, p_nuevo_hash text)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
begin
  if p_nuevo_hash is null or p_nuevo_hash !~ '^[0-9a-f]{64}$' then return false; end if;
  if not public.empleado_es_dueno(p_pin_hash) then return false; end if;
  update public.empleado_admin
     set pin_hash = crypt(p_nuevo_hash, gen_salt('bf'))
   where id = 1;
  return true;
end;
$$;

-- ---------------------------------------------------------------------------
-- Configuración pública y precios
-- ---------------------------------------------------------------------------

create or replace function public.empleado_config_publica()
returns jsonb language sql security definer
set search_path = public, extensions as $$
  select jsonb_build_object(
    'anuncio', anuncio,
    'precio_mes', precio_mes,
    'precio_anual', precio_anual,
    'precio_creditos_50', precio_creditos_50,
    'precio_creditos_150', precio_creditos_150,
    'enlace_pago', enlace_pago,
    'transferencia', transferencia,
    'prueba_dias', prueba_dias)
  from public.empleado_config where id = 1;
$$;

-- Solo el dueño guarda precios/anuncio/datos de cobro, desde su panel.
-- La firma cambió (sin precio de instalación, con precios de créditos):
-- se borra la versión vieja para que no queden dos funciones.
drop function if exists public.empleado_guardar_config(text, text, int, int, int, text, text);
create or replace function public.empleado_guardar_config(
  p_pin_hash text, p_anuncio text, p_precio_mes int, p_precio_anual int,
  p_precio_creditos_50 int, p_precio_creditos_150 int, p_enlace_pago text,
  p_transferencia text)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
begin
  if not public.empleado_es_dueno(p_pin_hash) then return false; end if;
  insert into public.empleado_config (id) values (1) on conflict (id) do nothing;
  update public.empleado_config set
    anuncio             = left(coalesce(p_anuncio, anuncio), 300),
    precio_mes          = greatest(0, least(coalesce(p_precio_mes, precio_mes), 100000)),
    precio_anual        = greatest(0, least(coalesce(p_precio_anual, precio_anual), 100000)),
    precio_creditos_50  = greatest(0, least(coalesce(p_precio_creditos_50, precio_creditos_50), 100000)),
    precio_creditos_150 = greatest(0, least(coalesce(p_precio_creditos_150, precio_creditos_150), 100000)),
    enlace_pago        = left(coalesce(p_enlace_pago, enlace_pago), 500),
    transferencia      = left(coalesce(nullif(btrim(p_transferencia), ''), 'por confirmar'), 500),
    actualizado        = now()
  where id = 1;
  return true;
end;
$$;

-- ---------------------------------------------------------------------------
-- Registro de negocios, prueba de 7 días y referidos
-- ---------------------------------------------------------------------------

-- Registra un negocio y arranca su prueba. Idempotente por p_id: si ya
-- existe, actualiza sus datos básicos y devuelve su estado SIN reiniciar la
-- prueba. Genera su codigo_referido único y corto. Si viene referido por el
-- código de otro negocio (válido, no él mismo, primera vez), el referidor
-- gana descuento_disponible = true (un mes), con tope de 5 referidos
-- premiados por mes por referidor.
create or replace function public.empleado_registrar_negocio(
  p_id text, p_nombre text, p_giro text, p_whatsapp text, p_correo text,
  p_ciudad text, p_referido_por text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_neg public.empleado_negocios%rowtype;
  v_codigo text;
  v_alfabeto constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_i int;
  v_intento int := 0;
  v_prueba_dias int;
  v_referidor public.empleado_negocios%rowtype;
  v_ref_codigo text := upper(btrim(coalesce(p_referido_por, '')));
  v_insertado int;
  v_premiados_mes int;
begin
  if char_length(v_id) < 4 or char_length(v_id) > 100
     or v_id !~ '^[A-Za-z0-9_-]+$' then
    return jsonb_build_object('ok', false, 'estado', 'basico',
      'prueba_hasta', null, 'codigo_referido', null,
      'mensaje', 'Identificador de negocio no válido.');
  end if;

  -- Ya registrado: actualizar datos básicos, nunca reiniciar la prueba.
  select * into v_neg from public.empleado_negocios where id = v_id;
  if found then
    update public.empleado_negocios set
      nombre     = left(coalesce(nullif(btrim(p_nombre), ''), nombre), 120),
      giro       = left(coalesce(nullif(btrim(p_giro), ''), giro), 60),
      whatsapp   = left(coalesce(nullif(btrim(p_whatsapp), ''), whatsapp), 30),
      correo     = left(coalesce(nullif(btrim(p_correo), ''), correo), 120),
      ciudad     = left(coalesce(nullif(btrim(p_ciudad), ''), ciudad), 80),
      ultimo_uso = now()
    where id = v_id
    returning * into v_neg;
    return jsonb_build_object('ok', true,
      'estado', public.empleado_estado_calc(v_neg.pausado, v_neg.activo_hasta, v_neg.prueba_hasta),
      'prueba_hasta', v_neg.prueba_hasta,
      'codigo_referido', v_neg.codigo_referido,
      'mensaje', 'Tu negocio ya estaba registrado; tu prueba no se reinicia.');
  end if;

  select prueba_dias into v_prueba_dias from public.empleado_config where id = 1;
  v_prueba_dias := coalesce(v_prueba_dias, 7);

  -- Código de referido único y corto: HV-XXXXXX (sin letras que se confundan).
  loop
    v_intento := v_intento + 1;
    v_codigo := 'HV-';
    for v_i in 1..6 loop
      v_codigo := v_codigo || substr(v_alfabeto,
        1 + floor(random() * char_length(v_alfabeto))::int, 1);
    end loop;
    exit when not exists (select 1 from public.empleado_negocios
                          where codigo_referido = v_codigo);
    if v_intento > 50 then
      return jsonb_build_object('ok', false, 'estado', 'basico',
        'prueba_hasta', null, 'codigo_referido', null,
        'mensaje', 'No se pudo registrar, intenta de nuevo.');
    end if;
  end loop;

  insert into public.empleado_negocios
    (id, nombre, giro, whatsapp, correo, ciudad, codigo_referido,
     referido_por, plan, prueba_hasta)
  values
    (v_id,
     left(btrim(coalesce(p_nombre, '')), 120),
     left(btrim(coalesce(p_giro, '')), 60),
     left(btrim(coalesce(p_whatsapp, '')), 30),
     left(btrim(coalesce(p_correo, '')), 120),
     left(btrim(coalesce(p_ciudad, '')), 80),
     v_codigo,
     nullif(left(v_ref_codigo, 30), ''),
     'prueba',
     now() + make_interval(days => v_prueba_dias))
  on conflict (id) do nothing
  returning * into v_neg;
  if not found then
    -- Carrera de doble registro al mismo tiempo: devolver el que ganó.
    select * into v_neg from public.empleado_negocios where id = v_id;
    return jsonb_build_object('ok', true,
      'estado', public.empleado_estado_calc(v_neg.pausado, v_neg.activo_hasta, v_neg.prueba_hasta),
      'prueba_hasta', v_neg.prueba_hasta,
      'codigo_referido', v_neg.codigo_referido,
      'mensaje', 'Tu negocio ya estaba registrado; tu prueba no se reinicia.');
  end if;

  -- Referido: el código debe existir, no ser él mismo, y cada negocio
  -- referido cuenta una sola vez (unique en empleado_referidos.referido).
  if v_ref_codigo <> '' and v_ref_codigo <> v_codigo then
    select * into v_referidor from public.empleado_negocios
     where codigo_referido = v_ref_codigo;
    if found and v_referidor.id <> v_id then
      insert into public.empleado_referidos (referidor, referido)
      values (v_referidor.id, v_id)
      on conflict (referido) do nothing;
      get diagnostics v_insertado = row_count;
      if v_insertado = 1 then
        select count(*) into v_premiados_mes
          from public.empleado_referidos
         where referidor = v_referidor.id and premiado
           and creado >= date_trunc('month', now());
        if v_premiados_mes < 5 then
          update public.empleado_referidos set premiado = true
           where referido = v_id;
          update public.empleado_negocios
             set descuento_disponible = true
           where id = v_referidor.id;
        end if;
      end if;
    end if;
  end if;

  return jsonb_build_object('ok', true, 'estado', 'prueba',
    'prueba_hasta', v_neg.prueba_hasta,
    'codigo_referido', v_neg.codigo_referido,
    'mensaje', 'Registro listo: tienes ' || v_prueba_dias ||
               ' días de prueba completa gratis.');
end;
$$;

-- Estado actual del negocio (la app lo consulta al abrir). Actualiza ultimo_uso.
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
      'codigo_referido', null);
  end if;
  return jsonb_build_object('existe', true,
    'estado', public.empleado_estado_calc(v_neg.pausado, v_neg.activo_hasta, v_neg.prueba_hasta),
    'prueba_hasta', v_neg.prueba_hasta,
    'activo_hasta', v_neg.activo_hasta,
    'plan', v_neg.plan,
    'codigo_referido', v_neg.codigo_referido);
end;
$$;

-- Activar con código único HV-XXXX-XXXX que Héctor entrega tras el pago.
-- Si el código ya lo usó otro negocio, se rechaza. Si lo vuelve a meter el
-- mismo negocio que ya lo canjeó, responde ok sin sumar meses otra vez.
-- Los meses se suman desde max(ahora, activo_hasta): renovar antes de vencer
-- nunca hace perder días ya pagados.
create or replace function public.empleado_activar_con_codigo(p_id text, p_codigo text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_cod public.empleado_codigos%rowtype;
  v_neg public.empleado_negocios%rowtype;
  v_nuevo timestamptz;
begin
  select * into v_cod from public.empleado_codigos
   where codigo = upper(btrim(coalesce(p_codigo, '')))
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Ese código no es válido. Revisa que esté bien escrito.');
  end if;

  select * into v_neg from public.empleado_negocios where id = v_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Primero registra tu negocio en la app y luego mete tu código.');
  end if;

  if v_cod.usado then
    if v_cod.negocio = v_id then
      return jsonb_build_object('ok', true, 'activo_hasta', v_neg.activo_hasta,
        'mensaje', 'Ese código ya estaba activado en tu negocio.');
    end if;
    return jsonb_build_object('ok', false, 'activo_hasta', null,
      'mensaje', 'Ese código ya fue usado por otro negocio. Cada código es único.');
  end if;

  v_nuevo := greatest(now(), coalesce(v_neg.activo_hasta, now()))
             + make_interval(months => v_cod.meses);
  update public.empleado_negocios set
    activo_hasta = v_nuevo,
    plan = case when v_cod.meses >= 12 then 'anual' else 'mensual' end,
    ultimo_uso = now()
  where id = v_id;
  update public.empleado_codigos set
    usado = true, negocio = v_id, usado_en = now()
  where codigo = v_cod.codigo;

  return jsonb_build_object('ok', true, 'activo_hasta', v_nuevo,
    'mensaje', '¡Listo! Tu empleado quedó activo por ' || v_cod.meses ||
               case when v_cod.meses = 1 then ' mes.' else ' meses.' end);
end;
$$;

-- Estado de referidos de un negocio: su código, cuántos negocios ha traído
-- y si tiene disponible su descuento de un mes.
create or replace function public.empleado_referido_estado(p_id text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_neg public.empleado_negocios%rowtype;
begin
  select * into v_neg from public.empleado_negocios
   where id = btrim(coalesce(p_id, ''));
  if not found then
    return jsonb_build_object('codigo', null, 'referidos', 0,
      'descuento_disponible', false);
  end if;
  return jsonb_build_object(
    'codigo', v_neg.codigo_referido,
    'referidos', (select count(*) from public.empleado_referidos
                  where referidor = v_neg.id),
    'descuento_disponible', v_neg.descuento_disponible);
end;
$$;

-- ---------------------------------------------------------------------------
-- Panel de dueño, acciones de administrador y códigos
-- ---------------------------------------------------------------------------

-- Todo el panel de Héctor en una sola llamada. Sin PIN correcto: {ok:false}.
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
        'estado', public.empleado_estado_calc(n.pausado, n.activo_hasta, n.prueba_hasta),
        'prueba_hasta', n.prueba_hasta, 'activo_hasta', n.activo_hasta,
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
        'estado', public.empleado_estado_calc(n.pausado, n.activo_hasta, n.prueba_hasta),
        'prueba_hasta', n.prueba_hasta, 'activo_hasta', n.activo_hasta,
        'saldo_creditos', n.saldo_creditos,
        'creado', n.creado, 'ultimo_uso', n.ultimo_uso)
        order by least(coalesce(n.activo_hasta, 'infinity'::timestamptz),
                       coalesce(n.prueba_hasta, 'infinity'::timestamptz)))
      from public.empleado_negocios n
      where not n.pausado
        and ((n.activo_hasta > now() and n.activo_hasta <= now() + interval '7 days')
          or ((n.activo_hasta is null or n.activo_hasta <= now())
              and n.prueba_hasta > now()
              and n.prueba_hasta <= now() + interval '7 days'))), '[]'::jsonb),
    'codigos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'codigo', c.codigo, 'meses', c.meses, 'usado', c.usado,
        'negocio', c.negocio, 'creado', c.creado)
        order by c.creado desc)
      from (select * from public.empleado_codigos
            order by creado desc limit 200) c), '[]'::jsonb));
end;
$$;

-- Acciones de Héctor sobre un negocio. Solo con PIN de dueño.
--   activar        suma meses (desde max(ahora, activo_hasta)), quita pausa
--                  y registra el pago si p_monto > 0.
--   pausar         pausa el negocio (su estado pasa a 'pausado').
--   reactivar      quita la pausa.
--   registrar_pago solo anota el pago en empleado_pagos (no activa).
create or replace function public.empleado_admin_negocio(
  p_pin_hash text, p_id text, p_accion text, p_meses int, p_monto int,
  p_nota text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_accion text := lower(btrim(coalesce(p_accion, '')));
  v_meses int := greatest(0, least(coalesce(p_meses, 0), 36));
  v_monto int := greatest(0, least(coalesce(p_monto, 0), 1000000));
  v_neg public.empleado_negocios%rowtype;
  v_nuevo timestamptz;
begin
  if not public.empleado_es_dueno(p_pin_hash) then
    return jsonb_build_object('ok', false, 'mensaje', 'PIN de dueño incorrecto.');
  end if;
  select * into v_neg from public.empleado_negocios where id = v_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'mensaje', 'Ese negocio no existe.');
  end if;

  if v_accion = 'activar' then
    if v_meses < 1 then v_meses := 1; end if;
    v_nuevo := greatest(now(), coalesce(v_neg.activo_hasta, now()))
               + make_interval(months => v_meses);
    update public.empleado_negocios set
      activo_hasta = v_nuevo, pausado = false,
      plan = case when v_meses >= 12 then 'anual' else 'mensual' end
    where id = v_id;
    if v_monto > 0 then
      insert into public.empleado_pagos (negocio, monto, meses, nota)
      values (v_id, v_monto, v_meses, left(btrim(coalesce(p_nota, '')), 200));
    end if;
    return jsonb_build_object('ok', true, 'activo_hasta', v_nuevo,
      'mensaje', 'Negocio activado por ' || v_meses ||
                 case when v_meses = 1 then ' mes.' else ' meses.' end);

  elsif v_accion = 'pausar' then
    update public.empleado_negocios set pausado = true where id = v_id;
    return jsonb_build_object('ok', true, 'mensaje', 'Negocio pausado.');

  elsif v_accion = 'reactivar' then
    update public.empleado_negocios set pausado = false where id = v_id;
    return jsonb_build_object('ok', true, 'mensaje', 'Negocio reactivado.');

  elsif v_accion = 'registrar_pago' then
    if v_monto <= 0 then
      return jsonb_build_object('ok', false,
        'mensaje', 'Escribe un monto mayor a cero para registrar el pago.');
    end if;
    insert into public.empleado_pagos (negocio, monto, meses, nota)
    values (v_id, v_monto, v_meses, left(btrim(coalesce(p_nota, '')), 200));
    return jsonb_build_object('ok', true,
      'mensaje', 'Pago de $' || v_monto || ' registrado.');

  else
    return jsonb_build_object('ok', false,
      'mensaje', 'Acción no válida: usa activar, pausar, reactivar o registrar_pago.');
  end if;
end;
$$;

-- Generar un código único legible HV-XXXX-XXXX. Solo el dueño.
create or replace function public.empleado_generar_codigo(
  p_pin_hash text, p_meses int, p_nota text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_meses int := greatest(1, least(coalesce(p_meses, 1), 36));
  v_alfabeto constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_codigo text;
  v_i int;
  v_intento int := 0;
begin
  if not public.empleado_es_dueno(p_pin_hash) then
    return jsonb_build_object('ok', false, 'codigo', null,
      'mensaje', 'PIN de dueño incorrecto.');
  end if;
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
  insert into public.empleado_codigos (codigo, meses, nota)
  values (v_codigo, v_meses, left(btrim(coalesce(p_nota, '')), 200));
  return jsonb_build_object('ok', true, 'codigo', v_codigo);
end;
$$;

-- ---------------------------------------------------------------------------
-- Créditos extra opcionales (solo extras, nunca lo básico)
-- Paquetes: 50 créditos por $49 y 150 por $99 MXN (precios en la config,
-- editables por Héctor). Héctor abona tras pago confirmado desde su panel;
-- el negocio gasta con validación en servidor y saldo nunca negativo.
-- Héctor tiene pase libre con créditos ilimitados (eso lo maneja la app con
-- su PIN de dueño; ningún negocio se cobra a sí mismo lo básico).
-- ---------------------------------------------------------------------------

-- Saldo e historial (últimos 50 movimientos) de un negocio.
create or replace function public.empleado_creditos_estado(p_id text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_saldo int;
begin
  select saldo_creditos into v_saldo from public.empleado_negocios
   where id = btrim(coalesce(p_id, ''));
  if not found then
    return jsonb_build_object('saldo', 0, 'movimientos', '[]'::jsonb);
  end if;
  return jsonb_build_object(
    'saldo', v_saldo,
    'movimientos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'tipo', m.tipo, 'cantidad', m.cantidad,
        'concepto', m.concepto, 'nota', m.concepto,
        'saldo_resultante', m.saldo_resultante, 'creado', m.creado)
        order by m.creado desc, m.id desc)
      from (select * from public.empleado_creditos_movimientos
            where negocio_id = btrim(coalesce(p_id, ''))
            order by creado desc, id desc limit 50) m), '[]'::jsonb));
end;
$$;

-- Abonar créditos tras pago confirmado. Solo el dueño.
-- p_cantidad positiva abona (compra si p_monto > 0, ajuste/cortesía si no);
-- p_cantidad negativa es ajuste de corrección y nunca deja saldo negativo.
-- Si p_monto > 0 también se registra en empleado_pagos (concepto créditos),
-- para que el ingreso del mes del panel cuadre.
create or replace function public.empleado_admin_creditos(
  p_pin_hash text, p_id text, p_cantidad int, p_monto int, p_nota text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_cantidad int := coalesce(p_cantidad, 0);
  v_monto int := greatest(0, least(coalesce(p_monto, 0), 1000000));
  v_saldo int;
  v_tipo text;
  v_concepto text := left(btrim(coalesce(p_nota, '')), 200);
begin
  if not public.empleado_es_dueno(p_pin_hash) then
    return jsonb_build_object('ok', false, 'saldo', null,
      'mensaje', 'PIN de dueño incorrecto.');
  end if;
  if v_cantidad = 0 or abs(v_cantidad) > 100000 then
    return jsonb_build_object('ok', false, 'saldo', null,
      'mensaje', 'Escribe una cantidad de créditos válida.');
  end if;

  update public.empleado_negocios
     set saldo_creditos = saldo_creditos + v_cantidad
   where id = v_id and saldo_creditos + v_cantidad >= 0
  returning saldo_creditos into v_saldo;
  if not found then
    if exists (select 1 from public.empleado_negocios where id = v_id) then
      return jsonb_build_object('ok', false,
        'saldo', (select saldo_creditos from public.empleado_negocios where id = v_id),
        'mensaje', 'El ajuste dejaría el saldo en negativo.');
    end if;
    return jsonb_build_object('ok', false, 'saldo', null,
      'mensaje', 'Ese negocio no existe.');
  end if;

  v_tipo := case when v_cantidad > 0 and v_monto > 0 then 'compra'
                 else 'ajuste' end;
  if v_concepto = '' then
    v_concepto := case when v_tipo = 'compra'
      then 'Compra de ' || v_cantidad || ' créditos'
      else 'Ajuste de créditos' end;
  end if;
  insert into public.empleado_creditos_movimientos
    (negocio_id, tipo, cantidad, saldo_resultante, concepto, monto_pagado)
  values (v_id, v_tipo, abs(v_cantidad), v_saldo, v_concepto,
          case when v_tipo = 'compra' then v_monto else 0 end);
  if v_tipo = 'compra' then
    insert into public.empleado_pagos (negocio, monto, meses, nota)
    values (v_id, v_monto, 0,
            left('Créditos: ' || v_cantidad || ' créditos. ' || v_concepto, 200));
  end if;

  return jsonb_build_object('ok', true, 'saldo', v_saldo,
    'mensaje', 'Saldo de créditos actualizado: ' || v_saldo || '.');
end;
$$;

-- Gastar créditos en un extra. Atómico y validado en servidor: cantidad
-- positiva con tope de 1,000 por operación y saldo nunca negativo.
create or replace function public.empleado_gastar_creditos(
  p_id text, p_cantidad int, p_concepto text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
  v_cantidad int := coalesce(p_cantidad, 0);
  v_saldo int;
  v_concepto text := left(btrim(coalesce(p_concepto, '')), 200);
begin
  if v_cantidad <= 0 or v_cantidad > 1000 then
    return jsonb_build_object('ok', false, 'saldo', null,
      'mensaje', 'Cantidad de créditos no válida.');
  end if;
  if v_concepto = '' then v_concepto := 'Extra'; end if;

  update public.empleado_negocios
     set saldo_creditos = saldo_creditos - v_cantidad, ultimo_uso = now()
   where id = v_id and saldo_creditos >= v_cantidad
  returning saldo_creditos into v_saldo;
  if not found then
    if exists (select 1 from public.empleado_negocios where id = v_id) then
      return jsonb_build_object('ok', false,
        'saldo', (select saldo_creditos from public.empleado_negocios where id = v_id),
        'mensaje', 'No te alcanzan los créditos para este extra. ' ||
                   'Lo básico de tu mensualidad sigue incluido.');
    end if;
    return jsonb_build_object('ok', false, 'saldo', null,
      'mensaje', 'Primero registra tu negocio en la app.');
  end if;

  insert into public.empleado_creditos_movimientos
    (negocio_id, tipo, cantidad, saldo_resultante, concepto, monto_pagado)
  values (v_id, 'gasto', v_cantidad, v_saldo, v_concepto, 0);

  return jsonb_build_object('ok', true, 'saldo', v_saldo,
    'mensaje', 'Listo, te quedan ' || v_saldo || ' créditos.');
end;
$$;

-- ---------------------------------------------------------------------------
-- Descargas anónimas y respaldo del negocio
-- ---------------------------------------------------------------------------

-- Suma una descarga anónima y devuelve el total. Sin datos personales.
create or replace function public.empleado_contar_descarga()
returns int language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_total bigint;
begin
  insert into public.empleado_descargas (id, total) values (1, 1)
  on conflict (id) do update
    set total = public.empleado_descargas.total + 1, actualizado = now()
  returning total into v_total;
  return v_total::int;
end;
$$;

-- Respaldo en la nube del negocio (catálogo, ajustes, etc. que manda la app).
-- Límite ~500 KB; el negocio debe estar registrado.
create or replace function public.empleado_sincronizar(p_id text, p_datos jsonb)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
declare
  v_id text := btrim(coalesce(p_id, ''));
begin
  if p_datos is null or octet_length(p_datos::text) > 512000 then
    return false;
  end if;
  if not exists (select 1 from public.empleado_negocios where id = v_id) then
    return false;
  end if;
  insert into public.empleado_respaldos (negocio, datos)
  values (v_id, p_datos)
  on conflict (negocio) do update
    set datos = excluded.datos, actualizado = now();
  update public.empleado_negocios set ultimo_uso = now() where id = v_id;
  return true;
end;
$$;

create or replace function public.empleado_respaldo(p_id text)
returns jsonb language sql security definer
set search_path = public, extensions as $$
  select datos from public.empleado_respaldos
  where negocio = btrim(coalesce(p_id, ''));
$$;

-- ---------------------------------------------------------------------------
-- Permisos: execute SOLO para anon (la llave pública de la app) y solo en
-- las funciones del contrato. Ninguna lectura directa de tablas.
-- ---------------------------------------------------------------------------
revoke all on function public.empleado_estado_dueno() from public, authenticated;
revoke all on function public.empleado_reclamar_dueno(text) from public, authenticated;
revoke all on function public.empleado_es_dueno(text) from public, authenticated;
revoke all on function public.empleado_cambiar_pin(text, text) from public, authenticated;
revoke all on function public.empleado_config_publica() from public, authenticated;
revoke all on function public.empleado_guardar_config(text, text, int, int, int, int, text, text) from public, authenticated;
revoke all on function public.empleado_registrar_negocio(text, text, text, text, text, text, text) from public, authenticated;
revoke all on function public.empleado_estado_negocio(text) from public, authenticated;
revoke all on function public.empleado_activar_con_codigo(text, text) from public, authenticated;
revoke all on function public.empleado_panel(text) from public, authenticated;
revoke all on function public.empleado_admin_negocio(text, text, text, int, int, text) from public, authenticated;
revoke all on function public.empleado_generar_codigo(text, int, text) from public, authenticated;
revoke all on function public.empleado_contar_descarga() from public, authenticated;
revoke all on function public.empleado_sincronizar(text, jsonb) from public, authenticated;
revoke all on function public.empleado_respaldo(text) from public, authenticated;
revoke all on function public.empleado_referido_estado(text) from public, authenticated;
revoke all on function public.empleado_creditos_estado(text) from public, authenticated;
revoke all on function public.empleado_admin_creditos(text, text, int, int, text) from public, authenticated;
revoke all on function public.empleado_gastar_creditos(text, int, text) from public, authenticated;

grant execute on function public.empleado_estado_dueno() to anon;
grant execute on function public.empleado_reclamar_dueno(text) to anon;
grant execute on function public.empleado_es_dueno(text) to anon;
grant execute on function public.empleado_cambiar_pin(text, text) to anon;
grant execute on function public.empleado_config_publica() to anon;
grant execute on function public.empleado_guardar_config(text, text, int, int, int, int, text, text) to anon;
grant execute on function public.empleado_registrar_negocio(text, text, text, text, text, text, text) to anon;
grant execute on function public.empleado_estado_negocio(text) to anon;
grant execute on function public.empleado_activar_con_codigo(text, text) to anon;
grant execute on function public.empleado_panel(text) to anon;
grant execute on function public.empleado_admin_negocio(text, text, text, int, int, text) to anon;
grant execute on function public.empleado_generar_codigo(text, int, text) to anon;
grant execute on function public.empleado_contar_descarga() to anon;
grant execute on function public.empleado_sincronizar(text, jsonb) to anon;
grant execute on function public.empleado_respaldo(text) to anon;
grant execute on function public.empleado_referido_estado(text) to anon;
grant execute on function public.empleado_creditos_estado(text) to anon;
grant execute on function public.empleado_admin_creditos(text, text, int, int, text) to anon;
grant execute on function public.empleado_gastar_creditos(text, int, text) to anon;

-- © 2026 Héctor Valencia — Tu Empleado Virtual v1.0

-- ===========================================================================
-- v1.5 CÓDIGOS DE REGALO (migración aditiva, igual a migracion-v1.5-regalos.sql)
-- ===========================================================================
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
