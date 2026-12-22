# Capturas de PR

## Retención

El comentario de capturas de una PR mergeada o cerrada reciente debe
seguir mostrando sus imágenes aunque otras PR rendericen después.
La rama `ci/screenshots` conserva las carpetas de PR abiertas y las
de las 15 cerradas/mergeadas más recientes.

## Concurrencia

Las ejecuciones del workflow de capturas se serializan para que dos
PR no se pisen al recrear la rama huérfana.
