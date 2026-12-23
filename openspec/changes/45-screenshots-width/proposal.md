# 45-screenshots-width: propuesta

## Qué

En el comentario de capturas, la columna «Antes» se ve más pequeña
que «Después» aunque los PNG de cada par midan exactamente lo mismo.

Causa: el workflow inserta las imágenes sin ancho fijo
(`![before](...)` / `![after](...)`), así que GitHub reparte el
ancho de la tabla según la imagen más ancha de cada columna. Si en
«Después» hay una captura apaisada (p. ej. 2342 px) y en «Antes» lo
más ancho son 1280 px, «Después» recibe más espacio y «Antes» se
estrecha.

Arreglo en el workflow: insertar ambas imágenes con el mismo ancho
fijo, `<img alt="before" width="360" src="...">` y
`<img alt="after" width="360" src="...">`, en los dos bloques que
generan el comentario.

## Criterios de éxito

- Antes y después se ven al mismo tamaño en el comentario de la PR.
- YAML válido; generación del comentario simulada en local con
  `width="360"` en ambas celdas.
- Sin cambios en qué pantallas se publican ni en la retención.
