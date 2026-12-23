# 42-screenshots-retention: propuesta

## Qué

Las capturas antes/después de una PR no deben desaparecer de su
comentario cuando la PR se mergea o cierra y otra PR renderiza las
suyas.

Causa raíz (visto en #131 selectores azules): el workflow
`screenshots.yml` recrea la rama huérfana `ci/screenshots` en cada
ejecución conservando solo las carpetas de PR abiertas
(`gh pr list --state open`) y borrando las de PR cerradas/mergeadas.
El comentario enlaza a `ci/screenshots/pr-<n>/...`, así que al
renderizar #141 EPG en reproductor, la carpeta `pr-131` se borró y
todas las imágenes del comentario de #131 quedaron rotas.

Arreglo en el workflow:

- Retención: conservar carpetas de PR abiertas y de las 15 PR
  cerradas/mergeadas más recientes. Tamaño acotado y capturas de una
  PR recién mergeada visibles durante mucho tiempo.
- Concurrencia: `concurrency: ci-screenshots` sin cancelar, para que
  dos PR renderizando a la vez no se pisen el force-push de la rama
  huérfana y una pierda su carpeta.

## Criterios de éxito

- Tras mergear una PR y renderizar otra, las imágenes del comentario
  de la mergeada siguen cargando.
- La rama `ci/screenshots` no crece sin límite (abiertas + 15).
- YAML válido; lógica de limpieza simulada localmente.
- Sin mergear hasta que Guillermo lo vea; el pegado del workflow va
  por navegador con su sesión (la GitHub App no tiene permiso
  `workflows`).
