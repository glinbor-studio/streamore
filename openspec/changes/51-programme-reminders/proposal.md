# 51-programme-reminders: propuesta

Recordatorios de programas desde la guía (#172).

## Qué

- La ficha de un programa futuro ofrece «Recordar» o «Quitar
  recordatorio». Los bloques con aviso llevan una campana.
- Junto a los saltos de la guía, un botón con la campana y el número
  de avisos abre la lista para quitarlos.
- Siempre hay dos avisos, 5 minutos antes y al empezar, y «Ver canal»
  abre el canal. Con 5 minutos o menos de margen, solo al empezar.
- Con la app cerrada avisa Android con una notificación. Con la app
  abierta se avisa dentro, en todas las plataformas.

## Cómo

- Alarmas del sistema en Kotlin, sin dependencias nuevas. Son exactas
  si el usuario permite «Alarmas y recordatorios», que se le explica
  una vez al poner un recordatorio. Sin ese permiso pueden llegar
  tarde.
- Al abrir la app desde la notificación se ve una pantalla de espera
  lisa hasta que entra el reproductor; el inicio se carga después,
  debajo.
- Se reprograman al reiniciar el dispositivo y al actualizar la app.
- Al refrescar la guía, un programa movido hasta 3 horas arrastra su
  aviso.
- Se guardan por cuenta, con el hash que ya existe, y se borran al
  cerrar sesión.

## Fuera de alcance

Avisos en Windows con la app cerrada, antelación configurable, series
completas, grabación y cambio automático de canal.
