# 62-arm-only-apk: propuesta

## Qué

- El APK solo lleva las piezas de los procesadores ARM, de 32 y 64 bits.

## Por qué

- Los plugins añadían también las suyas de Intel/AMD, sin las
  principales de Flutter. En un aparato así, la app podría instalarse y
  no abrirse.
- Sumaban unos 16 MB a la descarga.

## Cómo

- Gradle las excluye cuando la compilación no pide ese procesador. Los
  emuladores del PC lo piden, así que siguen funcionando.
- La CI y la release fallan si el APK lleva otro procesador.

## Límites

- Sigue sin haber versión para Android con Intel/AMD.
