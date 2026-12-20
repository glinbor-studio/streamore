# 20-trending-loading: propuesta

## Qué

Que la fila «Tendencias» de Películas y Series cargue en paralelo con el
catálogo y aparezca sin saltos: hueco reservado con esqueleto mientras carga
y fundido al llegar.

## Por qué

Hoy la fila aparece tarde y de golpe, empujando el resto de la pantalla:
los providers esperan a que el catálogo entero cargue antes de pedir a
TMDB, las 3 páginas de TMDB se piden en serie y, mientras tanto, la fila no
existe (altura cero), así que al llegar inserta su altura de golpe.

## Alcance

1. Pedir las tendencias a TMDB a la vez que el catálogo, no después; el
   cruce sigue necesitando ambos, pero la espera pasa a ser el máximo de
   las dos cargas en vez de la suma.
2. Pedir las 3 páginas de TMDB en paralelo, conservando el orden y el
   rango de cada título.
3. Mientras las tendencias cargan (y hay fuente TMDB), mostrar una fila
   esqueleto con la misma altura que la fila real, para que nada se mueva.
4. Fundido (fade-in) al pasar del esqueleto a la fila real.

## Fuera de alcance

- Caché de tendencias entre sesiones (posible segunda fase).
- Esperar a todo antes de pintar la pantalla.
- Cambios en el cruce, el orden o el contenido de la fila.

## Criterios de éxito

- La petición a TMDB empieza sin esperar al catálogo, y las 3 páginas se
  piden a la vez con el rango intacto.
- Mientras carga, el hueco de la fila está reservado; al llegar, nada se
  desplaza.
- Sin token o en modo Demo no hay fila ni esqueleto.
- Si TMDB falla, la fila desaparece en silencio y el resto funciona igual.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
