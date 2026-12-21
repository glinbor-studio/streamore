# 34-play-center-recent-cross: propuesta

## Qué

1. En «Seguir viendo», el play de reanudar va centrado sobre el póster,
   grande y semitransparente, con la crucecita arriba a la derecha como
   ahora.
2. En «Vistos hace poco», la crucecita para quitar el canal va arriba a
   la derecha, como en el resto de la app; la estrella de favorito pasa
   arriba a la izquierda y, si hay etiqueta Full HD/HD, debajo de ella.

## Por qué

El play en la esquina inferior derecha parecía el único sitio donde
tocar, cuando toda la tarjeta reproduce. Y la crucecita de recientes
estaba arriba a la izquierda, distinta al resto de sitios, y el dueño
no la veía en su móvil.

## Criterios de éxito

- Play centrado en tarjetas con progreso; sin progreso no aparece.
- Crucecita arriba a la derecha solo en «Vistos hace poco», con deshacer.
- Estrella arriba a la izquierda en esa fila, debajo de la etiqueta de
  calidad si la hay; en el resto de tarjetas sigue arriba a la derecha.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
