# 34-play-center-recent-cross: propuesta

## Qué

1. En «Seguir viendo» se quita el botón play del póster: toda la
   tarjeta ya reproduce al tocarla, así que el play solo confundía.
   Quedan la barra de progreso y la crucecita arriba a la derecha.
2. En «Vistos hace poco», la crucecita para quitar el canal va arriba a
   la derecha, como en el resto de la app; la estrella de favorito pasa
   arriba a la izquierda y, si hay etiqueta Full HD/HD, debajo de ella.
3. En «Favoritos» y en «Todos los canales», la estrella también va
   arriba a la izquierda, debajo de la etiqueta Full HD/HD si la hay:
   en todas las tarjetas de canales, para que no cambie de sitio entre
   filas.

## Por qué

El play en la esquina inferior derecha parecía el único sitio donde
tocar, cuando toda la tarjeta reproduce. Y la crucecita de recientes
estaba arriba a la izquierda, distinta al resto de sitios, y el dueño
no la veía en su móvil.

## Criterios de éxito

- Sin play en tarjetas de «Seguir viendo»; barra de progreso intacta.
- Crucecita arriba a la derecha solo en «Vistos hace poco», con deshacer.
- Estrella arriba a la izquierda en todas las tarjetas de canales
  («Vistos hace poco», «Favoritos» y «Todos los canales»), debajo de la
  etiqueta de calidad si la hay.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
