# 46-m3u-playlist: propuesta

Cierra #142. Acceso mediante lista M3U (URL) además de Xtream, con
Directo, Películas y Series también en M3U.

## Qué

En la pantalla de acceso, un selector azul **Xtream / Lista M3U** con
la estética de los selectores existentes. En M3U se pega la URL de la
lista y, opcionalmente, una URL EPG. La lista se descarga y se parsea
antes de entrar; si no hay entradas reproducibles no se crea sesión y
el error se explica en español sin mostrar la URL ni sus parámetros.
Se acepta `http` además de `https`: muchos proveedores sirven así.

Con una lista M3U:

- **Directo** como con Xtream: categorías por `group-title`, logos
  `tvg-logo`, búsqueda, favoritos, vistos hace poco, copias/calidades,
  zapping, lista lateral, «Elegir qué categorías se ven» y EPG si la
  cabecera declara `url-tvg`/`x-tvg-url` o hay URL EPG manual (la
  manual manda). Una EPG mala no impide ver canales.
- **Películas y Series** igualando la experiencia Xtream en lo
  posible, clasificando solo con señales fuertes: `type`/`tvg-type`
  explícito (`movie`/`series`), URL de reproducción con `/movie/` o
  `/series/`, y patrón de episodio `SxxExx` o
  `tvg-season`/`tvg-episode`. Series agrupadas por
  `tvg-serie`/`serie-title` o por título limpio, con temporadas.
  Películas con categorías por `group-title`, cartel desde
  `tvg-logo`, búsqueda, favoritos y progreso.
- Lo que no se clasifique con seguridad se queda en Directo como una
  categoría más, visible y reproducible. El nombre del grupo por sí
  solo no clasifica: un grupo de directo llamado «Cine» sigue en
  Directo. Nada se esconde ni se pierde.

## Cómo

- Nueva sesión M3U en el modelo sellado de sesión y repositorio M3U
  tras `CatalogRepository`, sin acoplar la UI al formato.
- URL de la lista y EPG opcional en almacenamiento seguro, nunca en
  claro. Migración compatible: las credenciales Xtream guardadas
  siguen entrando igual. Al reabrir se restaura sin pedir la URL; un
  fallo temporal de red al restaurar o refrescar no borra la sesión
  (reintento / cambiar fuente / cerrar sesión). Cerrar sesión borra
  la URL y los datos como con Xtream.
- Parser robusto: BOM, CRLF, atributos en distinto orden, entradas
  rotas sin tumbar la lista, URLs relativas, UTF-8 y Latin-1,
  timeout, redirecciones y límite de tamaño/entradas, parseo fuera
  del hilo de UI en listas grandes. IDs estables entre refrescos
  para que favoritos y recientes sobrevivan a una reordenación;
  duplicados deterministas.
- La URL de la lista, la EPG y cada URL de reproducción se tratan
  como credenciales: sin logs ni errores con ellas. Solo `http`/
  `https` para descargar la lista; protocolos de reproducción sin
  ampliar. Fixtures 100 % ficticios.

## Fuera de alcance

Fichero M3U local, varias listas/perfiles, cabeceras por canal
(`#EXTVLCOPT`/`#KODIPROP`), catch-up, convertir una URL
`get.php?...` en login Xtream y Stalker Portal.

## Criterios de éxito

- Elegir Xtream o Lista M3U en el acceso sin cambiar el flujo
  Xtream/Demo; con una M3U válida, Directo, Películas y Series
  funcionan como se describe arriba.
- Errores claros en español sin filtrar la URL; un fallo temporal no
  borra la sesión guardada.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
- Capturas antes/después del acceso y de las pantallas que difieran,
  con datos demo ficticios.
