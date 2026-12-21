# 35-channel-quality-chip: propuesta

## Qué

1. En las tarjetas de canales en vivo, un chip compacto abajo a la
   derecha muestra la calidad más alta por defecto («Full HD ▾»);
   con varias copias abre el selector al tocarlo, sin tapar el logo
   ni en tarjetas pequeñas. Tocar el resto reproduce la mejor copia.
   La pulsación larga sigue abriendo el selector. No hay etiqueta
   fija Full HD/HD arriba: la calidad vive solo en el chip. El chip
   sigue la estética de los selectores de la app («Categorías»:
   fondo claro translúcido, borde suave, texto semibold e icono
   expand-more, nada de pastilla negra) y va dentro de la zona del
   logo, sin pisar la línea que lo separa del nombre, también en
   tarjetas pequeñas. Norma general: seguir siempre la estética
   del resto de la aplicación.
2. La estrella de favorito se queda siempre en la esquina superior
   izquierda; la crucecita arriba a la derecha solo donde se puede
   quitar («Vistos hace poco»).
3. Favoritos y «Vistos hace poco» van por grupo/canal, no por copia:
   marcar o quitar vale para todas las copias y cada fila muestra una
   sola tarjeta por canal.

## Por qué

La agrupación por calidad y el selector ya existían, pero solo se
abrían con pulsación larga y sin ninguna pista visual, así que el
dueño no los veía. Además, favoritos y recientes por copia podían
duplicar el mismo canal en distinta calidad.

## Criterios de éxito

- Chip compacto «<calidad> ▾» abajo a la derecha con la mejor
  calidad y sin etiqueta fija duplicada arriba;
  al tocarlo se abre el selector sin reproducir.
- Tocar la tarjeta reproduce la mejor copia.
- Estrella arriba a la izquierda y crucecita arriba a la derecha
  como hasta ahora.
- Favoritos/recientes sin duplicados por copia; quitar un reciente
  quita el grupo entero y deshacer lo restaura.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
