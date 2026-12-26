# 51-programme-reminders: propuesta

Recordatorios de programas desde la guía (#172).

## Qué

- La ficha de un programa futuro ofrece «Recordar» o «Quitar
  recordatorio». Los bloques con aviso llevan una campana.
- Junto a los saltos de la guía, un botón con la campana y el número
  de avisos abre la lista para quitarlos.
- El aviso llega unos 10 minutos antes y «Ver canal» abre el canal.
  Con menos margen, se avisa al empezar.
- Con la app cerrada avisa Android con una notificación. Con la app
  abierta se avisa dentro, en todas las plataformas.

## Cómo

- Alarmas del sistema en Kotlin, sin dependencias nuevas. Son
  inexactas para no pedir un permiso especial: pueden llegar algo
  tarde si el móvil está en reposo.
- Se reprograman al reiniciar el dispositivo y al actualizar la app.
- Al refrescar la guía, un programa movido hasta 3 horas arrastra su
  aviso.
- Se guardan por cuenta, con el hash que ya existe, y se borran al
  cerrar sesión.

## Fuera de alcance

Avisos en Windows con la app cerrada, antelación configurable, series
completas, grabación y cambio automático de canal.
