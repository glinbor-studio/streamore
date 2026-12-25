# 48-provider-category-shelves: propuesta

Cierra #167. Las filas de Películas y Series pasan a depender de las
categorías que ofrece cada proveedor, sin fila fija de novedades.

## Qué

En Películas y Series, tras «Seguir viendo» (cuando existe) y
«Tendencias» de TMDB, siempre aparecía primero la fila fija «Recién
añadidas» y después una fila por cada categoría del proveedor, en el
orden que este las entrega. Con proveedores que organizan su
catálogo en categorías como «Estrenos» o por plataforma, la fila
fija ocupaba el primer sitio y la categoría buscada podía quedar muy
abajo. Además, «Recién añadidas» se ordena por la fecha de alta en
el catálogo del proveedor, que no siempre coincide con un estreno.

Ahora:

- «Seguir viendo» y «Tendencias» de TMDB se mantienen como hasta
  ahora; «Tendencias» es la única fila fija del catálogo.
- A continuación, una fila por cada categoría no vacía del
  proveedor, en su orden y con su nombre legible, cada una con
  «Ver todo» hacia esa categoría.
- Sin fila fija «Recién añadidas» cuando el proveedor ofrece
  categorías con títulos.
- Si no hay ninguna categoría con títulos (por ejemplo, una lista
  M3U sin grupos), una fila «Recién añadidas» de respaldo para que
  la sección no quede vacía; su «Ver todo» abre todo el catálogo.
- La rejilla de todo el catálogo sigue accesible: «Todas» en el
  selector de categorías la abre desde las filas de inicio, y la
  cruz vuelve a las filas. Buscador sin cambios. Mismo
  comportamiento en móvil, Windows y Android TV.

## Cómo

- `buildShelves` devuelve las filas de categoría en orden del
  proveedor y solo añade la fila de respaldo cuando ninguna
  categoría tiene títulos. Sin cambios de datos ni de red: las
  categorías y los títulos ya se descargan como hasta ahora.
- Tests de widget de las filas con categorías del proveedor, del
  respaldo sin categorías y de «Ver todo» por categoría, en
  Películas y en Series.

## Fuera de alcance

Reordenar, renombrar o destacar categorías concretas del proveedor
(por ejemplo, subir «Estrenos» por encima del orden recibido),
cambios en Directo, en «Mi lista» o en la fila «Tendencias», y
release nueva.
