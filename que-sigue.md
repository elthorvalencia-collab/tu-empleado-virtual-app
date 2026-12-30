# Qué sigue — Tu Empleado Virtual v1.8

© 2026 Héctor Valencia.

## v1.8 BLINDAJE PARA VENDER (2026-12-29)

- [ ] Publicar v1.8 (repo + release APK misma llave, SIN migración)
- [ ] Héctor capture sus datos de cobro en panel 👑 → «💳 Mis datos de cobro» y active «mostrar» cuando quiera cobrar (siguen «por confirmar», nunca por chat)
- [ ] Héctor apruebe kit de venta v1.7/v1.8 y a quién mandarlo (sin enviar hasta entonces)
- [ ] Prueba en Galaxy A25: guía 3 pasos, Ayuda/FAQ voz, borrar datos, cobro enmascarado

## v1.7 SELLO HV · EMPLEADO DEL GOLFO (2026-12-29)

- [x] Sello HV dorado, 4 escenas fotorrealistas nuevas con
      efectos (gaviotas, luciérnagas, lluvia/relámpago), recorrido
      película 35 s con voz, Tema HV, vibración, pantalla
      completa, guardar foto, póster HV con QR, letra grande y
      alto contraste. Sin migración; regalos v1.5 intactos.
- [x] Publicar v1.7 (hecho 2026-12-29, en vivo)
      y verificar en vivo; Héctor la prueba en su Galaxy A25.

## v1.6 ÉPICO Y REALISTA (2026-12-29)

- [x] Portada cinematográfica foto nueva + parallax, arte regalo/
      dueño/noche en arte.js diferido tras intro, conteo animado,
      confeti + sello dorado, sonidos suaves, voz portada, modo
      noche elegante auto/manual y día claro, descarga épica.
- [x] v1.6 publicada y verificada en vivo (Pages verde, release
      v1.6 Latest, APK misma llave).

## v1.5 códigos de regalo 🎁 (hecha el 2026-12-29)

- [x] Panel 👑: generar regalo (plan/duración/usos/vigencia/nota),
      copiar código, copiar mensaje listo, mandar por WhatsApp,
      lista con estado y apagar/reactivar.
- [x] Pantalla «🎁 Tengo un código de regalo» visible en inicio,
      pago y modo básico; canje gratis guardado, pase permanente
      etiquetado, errores derechos (inválido/vencido/apagado/sin
      usos), código pendiente se canjea solo tras registrarse.
- [x] Migración SQL aditiva idempotente en
      `servidor/migracion-v1.5-regalos.sql` + secciones numeradas en
      `servidor/secciones-v15/`; `schema-empleado.sql` completo
      actualizado. Sin borrar datos, PIN intacto, códigos viejos OK.
- [x] Migración aplicada en Supabase y verificada desde fuera
      (canje falso HTTP 200 ok:false, estado_dueno=true).
- [x] v1.5 publicada y verificada en vivo; pendiente que Héctor
      genere su primer código de regalo de prueba y lo canjee.

## v1.4.1 encabezado y avisos (hecha el 2026-12-29)

- [x] Captura real de Héctor: toast cortado abajo y header amontonado
      con la hora. Corregido con safe-area (arriba/abajo) y header en
      dos filas en celular; QA 360/390 con captura de header + toast.
- [ ] Publicar v1.4.1 (repo + release APK misma llave) y verificar en
      vivo; Héctor instala encima y confirma en su Galaxy.

## v1.4 revisión exhaustiva (hecha el 2026-12-29)

- [x] Auditoría completa (19 vistas, 116 clics sistemáticos, flujos,
      datos corruptos, migración, offline) y corrección de cada error:
      fechas locales, QR propio sin internet, botones seguros, panel
      sin bucles ni bypass, repintados sin borrar texto, validaciones.
      QA headless 83/83 + 18/18.
- [x] Publicada y verificada en vivo el 2026-12-29; Héctor creó su
      PIN de dueño y el servidor quedó conectado.

## v1.3 REALISMO (publicada el 2026-12-29)

- [x] Arte fotorrealista original (presentador + 6 giros) en `arte.js`
      diferido tras la intro: portada, demos con foto, bandeja/pago/
      reporte/cotización con cabecera fotográfica, demo guiada con
      escenas, descarga con foto y cartel. Modo fluido en celulares
      modestos.
- [x] Publicada y verificada en vivo el 2026-12-29.

## v1.2 (publicada el 2026-12-29)

- [x] Demo guiada 60 s con voz, pago fácil + «Ya pagué» + recordatorio
      de vencimiento, avisos en la app, catálogo con fotos (cotización
      y QR), reporte semanal en imagen, respaldo con un toque y aviso
      de respaldo viejo. Sin modo empleado humano (descartado por Héctor).

## v1.1 (publicada el 2026-12-29)

- [x] Demo inmediata + selector de plantillas por giro, bandeja de
      aprobaciones con filtros, reglas del negocio, métricas en portada,
      tooltip «● local», Reintentar sin perder borrador, migración v1.0.

## Para lanzar (v1.0, ya en vivo)

- [ ] Aplicar `servidor/schema-empleado.sql` en el proyecto Supabase
      compartido `consentidogs` (SQL Editor > New query > Run) y correr la
      prueba real de `servidor/README.md`.
- [ ] Héctor crea su PIN de dueño en el panel 👑 (una sola vez; no se manda
      por chat ni se anota en archivos).
- [ ] Capturar en el panel 👑 el enlace de pago y/o datos de transferencia
      (hoy «por confirmar») y confirmar precios $99/mes, anual $990 y
      créditos 50×$49 / 150×$99 (sin cobro de instalación).
- [ ] Generar la llave de firma en `keys/` (fuera del repo, jamás se sube)
      y compilar el APK con `scripts/build-apk.sh`.
- [ ] Publicar el repo `tu-empleado-virtual-app` (GitHub Pages), la página de
      descarga con QR, la versión iPhone `/app/` y el release `v1.0` con el
      APK, verificando hash y firma.
- [ ] Probar en el Galaxy A25: intro fluida, registro, prueba de 7 días,
      dictado por voz, subir logo, respuestas WhatsApp de un toque, código
      de activación, panel 👑 completo y modo sin internet.
- [ ] Negocio de prueba real (demo) y primera venta con el kit de
      `lanzamiento/kit-venta.md` — sin enviar nada hasta que Héctor apruebe
      a quién y cuándo.

## Después del lanzamiento

- [ ] WhatsApp automático real con cuenta oficial/API y permiso de cada
      negocio (hoy: respuestas listas de un toque, sin fingir).
- [ ] Avisos con la app cerrada (push) por conectar.
- [ ] Cobro en línea (Mercado Pago u otro) cuando Héctor lo decida; hoy la
      activación es con código único o desde su panel tras el pago.
- [ ] Recordatorios automáticos de vencimiento desde el panel 👑.
- [ ] Extras con créditos cuando se conecten (WhatsApp oficial automático,
      cotizaciones premium, sucursal/empleado extra, anuncios a clientes);
      lo básico jamás consume créditos.
- [ ] Play Store cuando Héctor decida (hoy APK descargable + web + iPhone).
- [ ] INDAUTOR/IMPI cuando Héctor decida registrar la obra/marca.

## Reglas que no se rompen

- ConsentiDogs y Pollos EL CORDERO son demos independientes: se muestran por
  separado, sin mezclarlos, y solo con permiso de sus dueños.
- No inventar negocios, precios ni descuentos: lo no confirmado va «por
  confirmar». El único descuento es el mes por referido.
- Cada código de activación es único y amarrado a un negocio.
- Sin anuncios ni contactos a clientes sin aprobación de Héctor.
