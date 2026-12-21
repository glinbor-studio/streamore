# 35-channel-quality-chip: propuesta

## Qué

1. En las tarjetas de canales en vivo con varias copias, un chip de
   calidad abajo a la derecha («Full HD ▾») abre el selector de
   calidades/copias al tocarlo. Tocar el resto de la tarjeta reproduce
   la mejor copia. La pulsación larga sigue abriendo el selector.
2. La estrella de favorito se queda siempre arriba a la izquierda,
   debajo de la etiqueta Full HD/HD si la hay; la crucecita arriba a
   la derecha solo donde se puede quitar («Vistos hace poco»).
3. Favoritos y «Vistos hace poco» van por grupo/canal, no por copia:
   marcar o quitar vale para todas las copias y cada fila muestra una
   sola tarjeta por canal.

## Por qué

La agrupación por calidad y el selector ya existían, pero solo se
abrían con pulsación larga y sin ninguna pista visual, así que el
dueño no los veía. Además, favoritos y recientes por copia podían
duplicar el mismo canal en distinta calidad.

## Criterios de éxito

- Chip «<calidad> ▾» abajo a la derecha solo en tarjetas con copias;
  al tocarlo se abre el selector sin reproducir.
- Tocar la tarjeta reproduce la mejor copia.
- Estrella arriba a la izquierda y crucecita arriba a la derecha
  como hasta ahora.
- Favoritos/recientes sin duplicados por copia; quitar un reciente
  quita el grupo entero y deshacer lo restaura.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
