# 71-amazon-build: propuesta

## Qué

- La release genera también `streamore-amazon.apk`, la versión para la tienda de
  Amazon (Fire TV).
- Esa versión no avisa de actualizaciones ni puede instalar aplicaciones. En
  «Actualizaciones» y en la Ayuda dice que viene de la tienda de Amazon.

## Por qué

- A esa versión la actualiza la tienda. Si la app se actualizara sola, podría
  ser motivo de rechazo.

## Cómo

- Nuevo canal `amazon`, como el de Microsoft Store.
- Un manifiesto propio quita el permiso para instalar aplicaciones. El CI lo
  comprueba en cada PR y la release en el APK final.
- El APK queda como archivo interno de la release. No se publica en GitHub.

## Límites

- Falta la ficha de la tienda: imágenes, textos y guía de envío.
