# Servidor de Tu Empleado Virtual v1.0

© 2026 Héctor Valencia.

La app usa el **mismo proyecto Supabase compartido `consentidogs`** que las
demás apps de Héctor. No se crea proyecto nuevo ni se toca ninguna tabla de
ConsentiDogs, Pollos EL CORDERO u otra app: todo lo de esta app lleva el
prefijo `empleado_`.

- URL del proyecto: `https://vweddychhwlahzvaeziw.supabase.co`
- Llave pública (publishable, va en la app y está protegida por RLS):
  `sb_publishable_C83NrGFHtGO40ve5fly8Iw_7I37UXb1`
- Nunca se usa ni se comparte la llave `service_role` en la app.

## Cómo aplicarlo (una sola vez, paso a paso)

1. Entra a [supabase.com](https://supabase.com) con la cuenta de siempre y
   abre el proyecto **`consentidogs`**.
2. En el menú izquierdo entra a **SQL Editor**.
3. Toca **New query**.
4. Abre el archivo `schema-empleado.sql` de esta carpeta, cópialo **completo**
   y pégalo en el editor.
5. Toca **Run** (o Ctrl+Enter).
6. Debe terminar sin errores («Success. No rows returned» es normal).
   El script es idempotente: si se corre otra vez, no borra datos ni duplica
   nada, solo actualiza las funciones.

> Antes de publicar la app, el esquema ya debe estar aplicado; si no, el
> registro de negocios y el panel 👑 no van a responder.

## Qué crea

Tablas (todas con RLS activado, sin lectura pública; todo pasa por funciones):

| Tabla | Para qué |
|---|---|
| `empleado_admin` | Dueño único (Héctor) y su PIN guardado con bcrypt. Se reclama una sola vez. |
| `empleado_config` | Anuncio, precios ($99/mes, $990/año, créditos 50×$49 y 150×$99), enlace de pago, transferencia («por confirmar») y días de prueba (7). Sin cobro de instalación. |
| `empleado_negocios` | Negocios registrados: datos que ellos escriben, prueba, activación, pausa, código de referido. |
| `empleado_codigos` | Códigos únicos `HV-XXXX-XXXX` de activación que genera Héctor. |
| `empleado_pagos` | Pagos que Héctor registra desde su panel (ingreso del mes). |
| `empleado_referidos` | Quién trajo a quién; cada referido cuenta una vez, tope 5 premiados/mes. |
| `empleado_descargas` | Contador anónimo de descargas (solo un número). |
| `empleado_respaldos` | Respaldo en la nube de cada negocio (máx. ~500 KB). |
| `empleado_creditos_movimientos` | Historial de créditos extra por negocio (compra/gasto/ajuste); el saldo vive en `empleado_negocios.saldo_creditos`. |

Funciones RPC que usa la app (contrato fijo): `empleado_estado_dueno`,
`empleado_reclamar_dueno`, `empleado_es_dueno`, `empleado_cambiar_pin`,
`empleado_config_publica`, `empleado_guardar_config`,
`empleado_registrar_negocio`, `empleado_estado_negocio`,
`empleado_activar_con_codigo`, `empleado_panel`, `empleado_admin_negocio`,
`empleado_generar_codigo`, `empleado_contar_descarga`,
`empleado_sincronizar`, `empleado_respaldo`, `empleado_referido_estado`,
`empleado_creditos_estado`, `empleado_admin_creditos`,
`empleado_gastar_creditos`.

Seguridad, igual que en Taller de Inventos IA: el cliente manda el hash
SHA-256 del PIN con sal de la app (nunca el PIN en texto plano), el servidor
lo guarda además con bcrypt (pgcrypto), las funciones son `security definer`
con `search_path = public, extensions`, y la llave pública solo puede
ejecutar esas funciones: **no puede leer ninguna tabla directo**.

## Prueba real posterior (después de Run)

En el mismo SQL Editor, corre estas consultas de prueba (una por una) y
revisa que respondan como se indica. No crean dueño ni negocios de verdad:

```sql
-- 1) Todavía no hay dueño (antes de que Héctor cree su PIN): false
select public.empleado_estado_dueno();

-- 2) Config pública: mes 99, anual 990, créditos 50×49 y 150×99, prueba 7:
select public.empleado_config_publica();

-- 3) Un negocio que no existe: existe=false, estado=basico
select public.empleado_estado_negocio('prueba-inexistente');

-- 4) Panel sin PIN correcto: {"ok": false}
select public.empleado_panel('0000000000000000000000000000000000000000000000000000000000000000');

-- 5) Las tablas existen y son solo de esta app:
select table_name from information_schema.tables
where table_schema = 'public' and table_name like 'empleado\_%'
order by table_name;
```

Y en la app ya publicada, la prueba completa:

1. Héctor abre la app, entra a su panel 👑 y **crea su PIN** (esto reclama la
   cuenta de dueño y cierra el registro para siempre). El PIN no se manda por
   chat ni se anota en ningún archivo.
2. Registra un negocio de prueba: debe quedar en **prueba de 7 días** y
   aparecer en el panel 👑 con sus datos.
3. Desde el panel, genera un código `HV-XXXX-XXXX` de 1 mes y actívalo en el
   negocio de prueba: debe pasar a **activo**; meter el mismo código otra vez
   en el mismo negocio responde ok sin sumar otro mes, y en otro negocio se
   rechaza.
4. Pausa y reactiva el negocio de prueba desde el panel.
5. Revisa que los totales del panel (registrados, activos, prueba, vencidos,
   ingreso del mes, créditos vendidos del mes, descargas) cuadren.
6. Créditos: abona un paquete de prueba desde el panel (pago confirmado),
   gasta unos créditos en un extra y revisa saldo e historial; gastar más
   de lo que hay debe rechazarse sin dejar saldo negativo.

## Límites honestos

- WhatsApp automático de verdad solo con cuenta oficial/API de WhatsApp y
  permiso del negocio; mientras tanto la app prepara respuestas listas para
  enviar con un toque.
- Avisos con la app cerrada (push): por conectar.
- Cobro: «por confirmar» hasta que Héctor capture su enlace/transferencia en
  su panel 👑. Ningún dato bancario va escrito en el código.
