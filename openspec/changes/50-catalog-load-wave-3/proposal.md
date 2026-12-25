# 50-catalog-load-wave-3: propuesta

Fase 1 de #173: menos descargas y menos trabajo repetido al cargar
el catálogo, sin cambios visibles.

## Qué

- Entrar con una lista M3U la descarga una sola vez. Antes se bajaba
  para validarla y otra vez para crear el catálogo.
- Consultar la guía de un canal M3U usa la guía ya descargada. Antes
  se bajaba entera cada vez que el canal no tenía programa en curso.
- Agrupar copias de un título (4K, HD...) calcula la clave una vez por
  título y la calidad una vez por copia.
- Las descargas de listas y guías se acumulan como bytes, no como una
  lista de enteros, y ocupan bastante menos memoria.

## Cómo

- `M3uPlaylistHandoff` entrega la lista validada a la primera carga
  del catálogo, una sola vez y solo para la misma URL. Reintentar
  siempre vuelve al proveedor.
- `M3uCatalogRepository` recuerda la última guía no vacía para las
  consultas por canal y comparte la descarga en curso. El refresco de
  45 minutos sigue descargando.

## Fuera de alcance

Mediciones y marcas (fase 0), arranque sin bloqueo (fase 2), catálogo
en disco (fase 3), isolates (fase 4) y pósters (#56).
