# Capturas y tráiler de Microsoft Store

UI **real** de Streamore renderizada a 1920×1080 con un catálogo
**100 % ficticio** metido por la capa de datos (canales, EPG,
películas, series y Mi lista sembrados; arte generado en
`test/screenshots/store_art/`). Nada está compuesto ni pintado encima
de la interfaz y no hay proveedor real, marcas ni personas reales:
lo que se ve es lo que la app dibuja.

## Orden de subida y subtítulos

1. `01-directo-epg.png` — ES: Programa actual en cada canal ·
   EN: Current programme on every channel
2. `02-reproductor-lista-canales.png` — ES: Zapea sin salir del
   reproductor · EN: Zap without leaving the player
3. `03-peliculas-tendencias.png` — ES: Películas y tendencias ·
   EN: Movies and trending
4. `04-ficha-pelicula.png` — ES: Ficha completa de cada título ·
   EN: Full details for every title
5. `05-series.png` — ES: Series con tus episodios ·
   EN: Series with your episodes
6. `06-mi-lista.png` — ES: Mi lista, siempre a mano ·
   EN: My list, always at hand

Tráiler: `trailer-streamore.mp4` (1920×1080, H.264 yuv420p,
sin audio; intro/cierre con logo, zoom suave, crossfades y
rótulos ES). El yuv420p es importante: un tráiler yuv444 no se
reproduce en la mayoría de navegadores y móviles.

## Diferenciadores para la ficha

Streamore está en **Windows y Android** con la misma experiencia,
algo que la mayoría de reproductores IPTV no ofrece (TiviMate no
tiene Windows ni móvil; IPTV Smarters cubre ambas mal). En Android
además tiene **ventana flotante PiP** con pausa y
anterior/siguiente en series y zapping en directo. Eso va en el
texto de la ficha y en el tráiler (tarjeta de intro/cierre), no en
las capturas de Windows: pintar un PiP de Android sobre la UI de
Windows sería inventar interfaz.

Características ES para Partner Center:

- Zapping entre canales y lista lateral sin salir del reproductor
- Programa actual y progreso en cada tarjeta de canal (EPG)
- Selector de calidad por canal (Full HD/HD/SD)
- Favoritos y recientes sin duplicados por calidad
- Windows y Android: la misma app en PC y móvil
- En Android, ventana flotante PiP con pausa y anterior/siguiente
- Sin telemetría; no incluye canales ni credenciales

Features EN:

- Channel zapping and side channel list without leaving the player
- Current programme and progress on every channel card (EPG)
- Per-channel quality picker (Full HD/HD/SD)
- Favourites and recents deduplicated by quality
- Windows and Android: the same app on PC and phone
- On Android, a floating PiP window with pause and previous/next
- No telemetry; no channels or credentials included

## Regenerar (cada release)

```bash
./tool/generate_store_assets.sh
```

Eso corre `test/screenshots/store_screenshots_test.dart` con
`STORE_SCREENSHOTS_DIR=docs/screenshots/store` (sin esa variable la
suite se salta, así que CI nunca la renderiza) y reconstruye el
tráiler con `tool/generate_store_trailer.py` (necesita `ffmpeg`).
Revisar visualmente el resultado antes de subirlo a Partner Center:
si la UI cambió, las capturas deben enseñar la UI nueva.

### Automatizarlo en la release

El workflow de release no se puede editar desde la API de GitHub
(la app no tiene permiso `workflows`), así que este paso queda
documentado para pegarlo a mano en `.github/workflows/release.yml`
como job o paso tras crear la release. Genera los assets desde el
tag y los deja como artifact para subirlos a Partner Center (la
subida a la Store sigue siendo manual):

```yaml
  store-assets:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - run: sudo apt-get update && sudo apt-get install -y ffmpeg fonts-dejavu-core
      - run: ./tool/generate_store_assets.sh
      - uses: actions/upload-artifact@v4
        with:
          name: store-assets
          path: docs/screenshots/store/
```

Hasta que se pegue, regenerar a mano con el script antes de cada
envío a la Store.
