# 65-help-tv-phone: propuesta

Resuelve la #210 [Feature] Ayuda en la tele y en el móvil con sus propias
instrucciones.

## Qué

- «Ayuda» está ahora en los tres aparatos: en el menú lateral, y en el menú
  de la cuenta del móvil.
- Cada uno enseña lo suyo: los atajos en Windows, los botones del mando en
  la tele y los gestos en el móvil.
- Arriba, en todos: para qué aparato es, la versión y de dónde viene.

## Cómo

- Una sola ventana de ayuda, `lib/app/help.dart`, con una lista por aparato.
- En la tele, el botón de cerrar empieza seleccionado y las flechas mueven
  el texto si no cabe.
- En una pantalla estrecha, las dos columnas pasan a una.
- Se dice «para la tele» y no «para Android TV» porque también vale para
  Fire TV.

## Límites

- En una tele, el menú lateral ya no cabe entero: «Cerrar sesión» aparece al
  bajar con el mando.
- Los mandos sin botón de menú no pueden abrir las opciones con él.

## Fuera de alcance

- Cambiar los botones del mando o los gestos.
- Un tutorial al abrir la app por primera vez.
