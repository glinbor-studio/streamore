# 38-channel-zapping: propuesta

Parte de #133 (1/3), cierra #134.

## Qué

En el reproductor en directo, zapear como en la tele: botones
anterior/siguiente con la lista desde la que se entró (rejilla
filtrada, Favoritos o Vistos hace poco), en el orden visible y con
vuelta al final de la lista. Botón de lista arriba a la derecha, separado de los
botones de reproducción, que abre un panel lateral estilo selectores de la app (azul, tarjeta con
borde, check en el canal actual) con logo, nombre limpio y calidad;
tocar un canal salta a él sin salir del reproductor. PiP y escritorio
zapean igual que con episodios. Zapear marca el canal en «Vistos hace
poco». Cada fila deja hueco para la línea EPG de la sub-issue 2.

## Por qué

Hasta ahora cambiar de canal obligaba a salir a la rejilla y buscar
otra vez; es el gesto básico de ver la tele.

## Cómo

Zapeo manual con un solo stream abierto cada vez: entregar cientos de
canales como playlist de mpv podría auto-avanzar si un stream cae.

## Criterios de éxito

- Anterior/siguiente recorren la lista de origen y dan la vuelta.
- El panel muestra la lista de origen con check en el canal actual.
- Zapear marca en «Vistos hace poco».
- Los botones de audio/subtítulos solo aparecen si hay más de una
  pista entre la que elegir (directo, películas y series); «EN
  DIRECTO» se queda como está.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
- La acción de capturas renderiza los controles reales en directo y
  el panel con datos demo, sin vídeo, y los publica antes/después.
