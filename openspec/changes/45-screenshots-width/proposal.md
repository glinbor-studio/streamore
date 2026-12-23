# 45-screenshots-width: propuesta

## Qué

En el comentario de capturas, la columna «Antes» se ve más pequeña
que «Después» aunque los PNG de cada par midan exactamente lo mismo,
también en la app móvil con `width="360"` fijo en ambas imágenes.

Causa: la tabla Markdown de tres columnas (Pantalla / Antes /
Después) reparte el ancho según el contenido de cada columna; la
columna del nombre y la imagen más ancha de «Después» estrechan
«Antes».

Arreglo en el workflow: una tabla HTML de dos columnas al 50 % por
pantalla, con el nombre como encabezado antes de la tabla:

```html
#### `android-6-live`
<table><tr><th width="50%">Antes</th><th width="50%">Después</th></tr>
<tr><td width="50%" valign="top"><img width="100%" ...></td>
<td width="50%" valign="top"><img width="100%" ...></td></tr></table>
```

en los dos bloques que generan el comentario.

## Criterios de éxito

- Antes y después se ven al mismo tamaño en el comentario de la PR,
  también en la app móvil.
- YAML válido; generación del comentario simulada en local con
  tablas de dos columnas al 50 %.
- Sin cambios en qué pantallas se publican ni en la retención.
