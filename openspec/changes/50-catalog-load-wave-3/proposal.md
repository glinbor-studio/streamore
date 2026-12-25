# 50-catalog-load-wave-3: propuesta

Cierra las fases 1 a 3 de #173: abrir sin esperar al proveedor,
catálogo inmediato desde el segundo arranque y menos descargas.

## Qué

- Entrar con una lista M3U la descarga una sola vez. Antes se bajaba
  para validarla y otra vez para crear el catálogo.
- Consultar la guía de un canal M3U usa la guía ya descargada. Antes
  se bajaba entera cada vez que el canal no tenía programa en curso.
- Agrupar copias de un título (4K, HD...) calcula la clave una vez por
  título y la calidad una vez por copia.
- Las descargas de listas y guías se acumulan como bytes, no como una
  lista de enteros, y ocupan bastante menos memoria.

- Al abrir con una cuenta Xtream guardada se entra directamente. La
  cuenta se comprueba por detrás: solo un rechazo o una cuenta
  caducada, confirmados en un segundo intento, llevan al acceso, con
  su mensaje. Sin red, se sigue dentro.
- El catálogo Xtream se guarda en el dispositivo. El siguiente
  arranque lo muestra al momento y lo actualiza por detrás.

## Cómo

- `M3uPlaylistHandoff` entrega la lista validada a la primera carga
  del catálogo, una sola vez y solo para la misma URL. Reintentar
  siempre vuelve al proveedor.
- `M3uCatalogRepository` recuerda la última guía no vacía para las
  consultas por canal y comparte la descarga en curso. El refresco de
  45 minutos sigue descargando.

- `FileCatalogSnapshots` guarda un JSON versionado por lista y cuenta,
  leído y escrito en un isolate. La carpeta usa el hash de cuenta que
  ya existe. Cerrar sesión lo borra, y una descarga que termine
  después no vuelve a escribir.
- `CachedCatalogRepository` sirve lo guardado y avisa solo si la
  descarga nueva es distinta; las pantallas conservan la lista
  anterior mientras cambian.
- Marcas de rendimiento nuevas en `docs/PERFORMANCE.md`.

## Fuera de alcance

- Guardar en disco catálogos M3U: sus URL pueden llevar credenciales.
- Isolates para ordenar y agrupar (fase 4), pendientes de medir.
- Pósters (#56).
