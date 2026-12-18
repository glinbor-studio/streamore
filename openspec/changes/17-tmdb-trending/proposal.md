# 17-tmdb-trending: propuesta

## Qué

Una fila «Tendencias» al principio de Películas y Series con los títulos del catálogo que están en la lista semanal de tendencias de TMDB.

## Por qué

El proveedor Xtream no da visualizaciones. Las apps IPTV modernas (IPTVX, AnyTV, UHF) resuelven «lo que se ve ahora» cruzando la lista de tendencias de TMDB con el catálogo del usuario.

## Alcance

1. Descargar las tendencias semanales de TMDB en español (3 páginas de películas y 3 de series, 20 títulos cada una) una vez por sesión.
2. Emparejar en el dispositivo por título limpio (sin «[4K]», «ES |», año, «Temporada N»…) en español u original, y año (±1; en series vale un año posterior).
3. Mostrar la fila con hasta 20 títulos, en orden de tendencia; oculta al buscar o filtrar por categoría.
4. Token de TMDB por `--dart-define=TMDB_READ_TOKEN` desde el secreto de CI `TMDB_READ_TOKEN` en el workflow de Release. Sin token, o en modo Demo, no hay fila.
5. Atribución: logo oficial de TMDB y «Tendencias semanales» bajo la fila, y diálogo con el logo y el aviso que pide TMDB.

## Fuera de alcance

- Cambiar el orden de la cuadrícula (eso es la PR del orden por tendencia).
- TV en directo, Trakt, recomendaciones personales, clave puesta por el usuario.

## Criterios de éxito

- Con token y un proveedor real, la fila muestra títulos del catálogo en tendencia.
- Ningún dato del proveedor ni del catálogo sale del dispositivo; solo GET fijos a api.themoviedb.org.
- Si TMDB falla, la fila desaparece y el resto funciona igual.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
