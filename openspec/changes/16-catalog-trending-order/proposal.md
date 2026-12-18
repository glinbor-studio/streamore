# 16-catalog-trending-order: propuesta

## Qué

Que Películas y Series se ordenen por defecto por «tendencia»: arriba lo que acaba de llegar y está bien valorado, en todas las categorías.

## Por qué

El proveedor Xtream no da cuántas veces se ha visto cada título, así que «lo más visto» no se puede leer directamente. La tendencia combina los dos datos que sí da: la fecha de alta y la nota.

## Alcance

1. Puntuación = nota (0-10; sin nota cuenta como 5) / (1 + días desde el alta / 14).
2. Una película (no una serie) estrenada más de un año antes de su alta (un clásico resubido) se envejece por su año de estreno.
3. Sin fecha de alta se usa la mitad del año de estreno; sin ninguna fecha, al final.
4. En Series la fecha de alta es la última actualización, así que un episodio nuevo la sube.
5. TV en directo mantiene el orden del proveedor.

## Fuera de alcance

- Popularidad externa (TMDB u otros) y orden elegible por el usuario.

## Criterios de éxito

- Al abrir Películas o Series, y en cada categoría, lo nuevo y bien valorado aparece primero.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
