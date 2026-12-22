# 37-pip-play-pause: propuesta

## Qué

Al tocar la ventanita PiP de Android, además de los controles del
sistema (ajustes arriba a la izquierda, cruz de cerrar arriba a la
derecha y pantalla completa abajo a la derecha), un botón centrado
de pausa mientras se reproduce y de play mientras está en pausa,
para parar y continuar sin volver a la app.

## Por qué

Hasta ahora la ventanita solo dejaba expandir o cerrar: para pausar
había que volver al reproductor entero.

## Criterios de éxito

- Una sola RemoteAction centrada: pausa si reproduce, play si está
  en pausa, y el icono cambia al cambiar el estado, también con la
  ventana ya flotando.
- Tocarla pausa/continúa la reproducción sin salir del PiP.
- Los controles del sistema quedan donde están.
- `flutter analyze --fatal-infos` y `flutter test` en verde.

## Ampliación: anterior/siguiente en series

En episodios, la fila inferior lleva episodio anterior, pausa/play
y episodio siguiente, como YouTube; en directo y películas solo
pausa/play. Anterior/siguiente solo aparecen si hay episodio en esa
dirección y se actualizan al cambiar de episodio.
