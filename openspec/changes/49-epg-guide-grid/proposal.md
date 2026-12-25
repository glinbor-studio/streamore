# 49-epg-guide-grid: propuesta

Cierra #166. Directo gana una guía EPG completa en rejilla, con
todos los canales y su programación en un eje temporal, además de
la vista de canales de siempre.

## Qué

Hasta ahora la guía solo se veía a trozos: la línea del programa
actual en cada tarjeta de canal y la programación de un canal
dentro del reproductor. Para saber qué echan esta noche en otro
canal había que entrar en cada uno o salir de la aplicación. Es
lo que más pide el público de directo y tele: la parrilla de
toda la vida.

Ahora, en Directo:

- Un selector «Canales | Guía» arriba. «Canales» es la vista
  actual, sin cambios; «Guía» abre la rejilla.
- La rejilla pone un canal por fila y el tiempo en horizontal,
  con una ventana visible de dos horas que se desplaza en el
  tiempo, la línea de «ahora» marcada y el programa en curso
  distinguido del pasado y del futuro. Funciona en Android TV,
  Windows y móvil, tanto en horizontal como en vertical.
- Saltos rápidos «Ahora», «Esta noche» (hoy a las 21:00) y
  «Mañana» (mañana a las 08:00), con la etiqueta del día visible
  («Hoy · viernes 25 dic», «Mañana · sábado 26 dic»).
- Con mando, el foco se mueve por la rejilla canal a canal y
  programa a programa, y recuerda dónde estaba al volver de
  reproducir o de la ficha.
- Al elegir un programa se abre su ficha con título, horario,
  duración y sinopsis cuando la guía la trae, y desde ahí se
  puede reproducir el canal.
- Los canales sin programación en la guía se muestran como «Sin
  guía» en su fila, sin huecos rotos; si ningún canal tiene
  guía, un estado vacío lo explica en vez de una rejilla en
  blanco.

## Cómo

- Sin descargas nuevas: la rejilla se construye con la guía que
  ya se descarga para las tarjetas y el reproductor. Si la guía
  no está o un canal no aparece en ella, esa fila queda «Sin
  guía».
- Lógica pura en `epg_grid.dart`: suelo a la media hora, origen
  del eje e inicio de la ventana inicial, saltos de esta noche y
  mañana, fase de cada programa (pasado, en curso, futuro) y
  bloques recortados a la ventana visible, descartando
  duraciones inválidas, duplicados y solapes entre programas
  (gana el primero). Etiquetas de día y duración en español sin
  dependencias nuevas.
- La rejilla virtualiza filas y bloques: solo se construye lo
  visible, para que cientos de canales no pesen al desplazar ni
  al mover el foco con el mando.

## Fuera de alcance

Recordatorios de programas, catch-up o ver programas ya
emitidos, buscador de programas, favoritos o recientes como
filtro de la rejilla, grabación, multiview y release nueva.
