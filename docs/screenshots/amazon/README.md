# Imágenes de la tienda de Amazon

Capturas de la interfaz **real** de Streamore en una tele, a 1920×1080, con el
mismo catálogo ficticio que las de Microsoft Store.

| Archivo | Campo de Amazon |
|---|---|
| `amazon-icono-tv-1280x720.png` | Icono de la app en Fire TV |
| `amazon-fondo-1920x1080.png` | Imagen de fondo: Amazon no admite logos ni títulos |
| `amazon-icono-512.png` y `amazon-icono-114.png` | Iconos generales, si los pide |
| `amazon-01…07` | Capturas, en ese orden (de 3 a 10) |

Se regeneran con `./tool/generate_store_assets.sh`. La release también las deja
en el artifact `store-assets`. Se revisan a ojo antes de subirlas.
