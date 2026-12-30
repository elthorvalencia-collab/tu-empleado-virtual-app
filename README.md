# Tu Empleado Virtual v1.8

© 2026 Héctor Valencia. Todos los derechos reservados.

Ayudante virtual para negocios locales de Tampico, Ciudad Madero y Altamira:
contesta mensajes, agenda citas y pedidos, recuerda pagos, lleva las cuentas
del día y habla como el dueño le enseñe. Sirve para todos los giros desde la
primera versión: citas, comida/pedidos, tienda, oficios a domicilio,
profesionista/independiente y giro personalizado. Cada negocio adapta su
vocabulario, preguntas y catálogo; la app **no inventa precios ni da
descuentos sin permiso del dueño**.

## Enlaces previstos

- App (Android y computadora): https://elthorvalencia-collab.github.io/tu-empleado-virtual-app/
- Descarga con QR: https://elthorvalencia-collab.github.io/tu-empleado-virtual-app/descarga.html
- iPhone: https://elthorvalencia-collab.github.io/tu-empleado-virtual-app/app/
- APK Android: release `v1.8` del repo `tu-empleado-virtual-app`
  (`tu-empleado-virtual-v1.8.apk`, se instala encima de la v1.7)

## v1.8 BLINDAJE PARA VENDER (2026-12-29)

Guía de primera vez en 3 pasos (saltable y revisible en Ayuda), privacidad y reglas en palabras simples dentro de la app, FAQ con voz, botón «Borrar mis datos de este celular» (no borra servidor ni panel 👑) y sección «💳 Mis datos de cobro» en el panel de Héctor: banco/titular/CLABE/concepto como borrador solo en su celular, CLABE enmascarada en panel, y solo se publica al servidor (RPC existente `empleado_guardar_config`, sin migración) si él activa «mostrar»; si no, el pago sigue «por confirmar». Sin cambios de precio ni de códigos de regalo.

## v1.7 SELLO HV · EMPLEADO DEL GOLFO (2026-12-29)

Identidad propia con Sello HV dorado en portada, panel 👑, regalo
🎁 y descarga. Ciclo de 4 escenas fotorrealistas originales nuevas
(amanecer dorado con gaviotas, atardecer Miramar, noche con
luciérnagas y tormenta tropical con lluvia y relámpago suave:
negocio abierto y seguro), automática según la hora o con botón.
Recorrido película de 35 segundos con voz y barras de cine,
Tema HV musical original, vibración en celebración/alerta,
pantalla completa, guardar foto de portada, póster único HV
descargable con QR real, letra grande y alto contraste. Sin
migración de servidor; códigos de regalo v1.5 intactos.

## v1.6 ÉPICO Y REALISTA (2026-12-29)

Portada cinematográfica con foto fotorrealista nueva (atardecer del
Golfo y calle de noche), arte nuevo para regalo 🎁 y panel 👑,
parallax suave, métricas con conteo animado, celebración con
confeti y sello dorado al canjear un regalo o activar, sonidos
suaves con silencio, voz explicativa en portada, modo noche
elegante automático/manual y día claro. Sin migración de servidor:
los códigos de regalo v1.5 siguen igual.

## v1.5 — códigos de regalo 🎁 (2026-12-29)

Héctor genera desde su panel 👑 códigos de regalo para su familia:
elige plan (mensual/anual/completo), duración (30 días, 6 meses,
1 año o sin vencimiento permanente), usos (1/5/10/personalizado
1–100), vigencia del código y nota para quién. Copia el código o
manda el mensaje listo por WhatsApp con el enlace de la app. Lista
de todos sus códigos con plan, duración, usos usados/restantes,
nota y estado, con apagar/reactivar. Quien lo recibe lo canjea en
«🎁 Tengo un código de regalo» y queda activo gratis; código
inválido, vencido, apagado o sin usos avisa derecho, y el mismo
negocio nunca gasta dos usos. Servidor: migración aditiva
`servidor/migracion-v1.5-regalos.sql` (sin borrar datos ni tocar el
PIN ya reclamado; códigos de activación viejos intactos). Si la
migración aún no se aplica, la app lo dice claro y el código no se
gasta. ConsentiDogs y Pollos EL CORDERO no se tocan (solo demos
separadas, como siempre).

## v1.4.1 — encabezado y avisos sin cortarse (2026-12-29)

Corrección vista en captura real de Héctor: el aviso verde «¡Listo!»
quedaba cortado abajo y el encabezado se amontonaba con la hora y los
botones. Ahora el encabezado va en dos filas limpias en celular
(título y © completos; «conectado», ← y 🏠 sin solapar) y tanto el
encabezado como los avisos respetan el margen de seguridad del
celular (safe-area arriba y abajo). Sin cambios de servidor, precio
ni panel de dueño.

## v1.4 — revisión exhaustiva (2026-12-29)

Corrección de errores hallados en auditoría completa: fechas en hora
local de México, QR propio sin internet (`qr.js`, también en el cartel
de descarga), botones de WhatsApp seguros con nombres con comillas,
datos corruptos que ya no tumban la app, panel de dueño sin bucles de
servidor y sin pase libre con PIN inventado sin servidor, repintados
que ya no borran lo escrito, arte que carga al saltar la intro, botón
atrás del celular, validaciones de montos/precios/WhatsApp/correo,
demo que no manda nada real y offline completo (arte + QR + iPhone).

## v1.3 REALISMO

Arte fotorrealista original (empleado presentador y escenas por giro:
comercio, citas, comida, taller, oficina y soporte) en `arte.js`,
cargado diferido después de la intro para no trabarla. Portada, demos,
bandeja, pago, reporte y cotización con foto; descarga con cartel.

## Modelo y precios (económicos, pensados para la zona)

- **Descarga e instalación gratis** para cada persona, sin cobro de
  instalación ni configuración.
- **Prueba completa de 7 días**, sin tarjeta.
- Mensualidad: **$99 MXN/mes** por negocio, o **anual $990 MXN**. Eso es
  todo lo que cuesta lo básico.
- **Créditos extra opcionales**: 50 créditos por **$49 MXN** o 150 por
  **$99 MXN**, solo para extras (mensajes automáticos con WhatsApp oficial
  cuando se conecte, cotizaciones premium, sucursal/empleado extra, anuncios
  a clientes). Nunca se cobran créditos por lo básico incluido en la
  mensualidad. Héctor tiene pase libre con créditos ilimitados.
- El uso completo de cada negocio se activa **solo con el permiso de Héctor
  después del pago**: con un código único `HV-XXXX-XXXX` amarrado a ese
  negocio (no compartible) o activándolo desde su panel 👑.
- Héctor es el único administrador general: desde su panel ve quién se
  registró, quién está activo, quién está en prueba, quién venció, los
  vencimientos de la semana, el ingreso del mes y el conteo de descargas.
  Las descargas anónimas solo cuentan como número; de los registrados solo
  se guardan los datos que ellos mismos escriben. Nada de espiar celulares.
- Referidos: si un negocio trae a otro con su código, gana un mes de
  descuento (tope 5 referidos premiados por mes).
- Los precios se editan solo desde el panel 👑 del dueño; la app los lee del
  servidor. Cobro «por confirmar» hasta que Héctor capture su enlace de pago
  o datos de transferencia en su panel.

## Qué hace

- Entrenamiento por voz: el dueño le enseña hablando (dictado en español).
- Respuestas de WhatsApp listas para enviar con un toque, con botón de
  cobrar/recordatorio de pago.
- Agenda de citas y pedidos con anti-plantones (recordatorios para que el
  cliente no falte).
- Cotización bonita con el logo del negocio.
- Corte del día por voz.
- QR propio por negocio.
- Modo sin internet y respaldo en la nube del negocio.
- Intro oficial de Héctor Valencia.
- **v1.1:** demo inmediata con selector de plantillas por giro (comercio,
  servicios/citas, atención/soporte, personalizado y más), bandeja de
  aprobaciones (el empleado propone cotizar/agendar/responder/cobrar/escalar
  y el dueño aprueba, edita o rechaza; nada se envía solo), historial con
  filtros Pendiente/Resuelto/Escalado, reglas del negocio editables (horario,
  cambios/cancelaciones, tope de descuento y monto máximo sin preguntar,
  escalamiento de reclamos), métricas en portada (tiempo ahorrado, tareas
  resueltas, respuesta promedio; en demo etiquetadas como ejemplo),
  explicación sencilla del indicador «● local», error de conexión con
  Reintentar sin perder el borrador, y migración limpia desde v1.0.
- **v1.3:** demo guiada de 60 segundos con voz es-MX apagable y
  resaltados (aprobar, cobrar, corte), pantalla de pago fácil con
  «Ya pagué» y recordatorio antes de vencer (datos de cobro solo si
  Héctor los capturó en su panel; si no, «por confirmar»), avisos
  dentro de la app (citas cercanas, fiados vencidos, propuestas
  pendientes; push con app cerrada etiquetado pendiente), catálogo
  con foto por producto/servicio visible en cotización y cartel QR,
  reporte semanal en imagen descargable/compartible y respaldo con
  un toque + restauración con aviso si lleva 14+ días sin respaldar.
  Sin modo empleado humano (Héctor lo descartó). Migración limpia
  desde v1.1, servidor intacto.

## Servidor

Proyecto Supabase compartido `consentidogs`
(`https://vweddychhwlahzvaeziw.supabase.co`), tablas solo con prefijo
`empleado_`, sin lectura pública: todo por funciones RPC protegidas.
Esquema e instrucciones en `servidor/schema-empleado.sql` y
`servidor/README.md`. La llave pública de la app está protegida por RLS;
ningún dato bancario ni PIN va escrito en el código.

## Límites honestos

- **WhatsApp automático de verdad** solo con cuenta oficial/API de WhatsApp
  y permiso del negocio. Antes de eso, la app prepara la respuesta y el dueño
  la envía con un toque; no se finge automatización que no existe.
- **Avisos con la app cerrada (push)**: por conectar.
- **Cobro en línea**: por confirmar; hoy la activación es manual con código
  o desde el panel después del pago acordado con Héctor.
- Sin internet la app sigue trabajando con lo guardado en el celular y
  sincroniza el respaldo cuando vuelve la red.

© 2026 Héctor Valencia
