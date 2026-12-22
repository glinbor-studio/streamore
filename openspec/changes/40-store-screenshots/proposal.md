# 40-store-screenshots: propuesta

## Qué

Las capturas y el tráiler de Microsoft Store viven en el repo
(`docs/screenshots/store/`) junto a su generador, para regenerarlos
en cada release en vez de depender de archivos sueltos en un PC.

- 6 capturas 1920×1080 de la UI real con catálogo 100 % ficticio
  por la capa de datos (EPG, zapping con lista, tendencias, ficha,
  series, Mi lista) y tráiler H.264 yuv420p con intro/cierre.
- Generador: `test/screenshots/store_screenshots_test.dart` +
  arte ficticio en `test/screenshots/store_art/` (JPEG, solo el
  usado), saltado salvo `STORE_SCREENSHOTS_DIR`, para que CI no lo
  renderice ni lo meta en el comentario de capturas de las PR.
- `tool/generate_store_assets.sh` regenera capturas y tráiler
  (`tool/generate_store_trailer.py`, ffmpeg).
- Diferenciadores en ficha y tráiler: Windows y Android, y PiP en
  Android. No en las capturas de Windows, que enseñan solo UI real
  de Windows.
- El snippet para automatizarlo en el workflow de release queda
  documentado en el README: la API de GitHub no permite editar
  workflows con los permisos actuales.

## Criterios de éxito

- `./tool/generate_store_assets.sh` regenera las 6 capturas y el
  tráiler desde el código actual.
- `flutter analyze --fatal-infos` y `flutter test` en verde, con la
  suite de Store saltada sin su variable.
- Sin contenido real, marcas ni personas en ningún asset.
