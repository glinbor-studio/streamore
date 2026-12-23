# 43-hide-live-categories: propuesta

Cierra #143 (fase 1: solo Directo). Películas y Series reutilizarán el
panel en una fase 2; aquí no se tocan.

## Qué

En TV en directo, el selector Categorías gana al final «Ocultar
categorías». Abre un panel con la estética azul de los selectores
(buscador, un interruptor por categoría y «Mostrar todas»). Junto al
selector, una marca discreta «N categorías ocultas» avisa de que hay
categorías escondidas, para que nadie piense que el proveedor perdió
canales; tocarla reabre el panel.

Al ocultar una categoría:

- Desaparece del selector y sus canales dejan de salir en «Todos los
  canales».
- Favoritos, Vistos hace poco y la búsqueda siguen encontrando esos
  canales: ocultar limpia la navegación, no borra ni bloquea nada. El
  zapping recorre la lista desde la que se entra, como hoy; la EPG y
  el reproductor no se tocan.
- Si se oculta la categoría seleccionada, se vuelve a «Todas». Si se
  ocultan todas, estado vacío con botón «Mostrar todas».

## Cómo

- Cada canal conserva **todas** sus categorías (`category_ids` del
  mapper Xtream; hoy solo se guardaba la primera): un canal en
  Deportes e Internacional sigue visible por Deportes aunque se
  oculte Internacional. Solo se esconde si todas sus categorías están
  ocultas; sin categorías, siempre visible.
- Persistencia por cuenta/fuente con el patrón
  `prefs_*_repository`, por id de categoría (no por nombre).
  Categorías nuevas del proveedor: visibles. Ids que ya no existen:
  se limpian al cargar las categorías.
- La selección se conserva al cerrar sesión, guardada por cuenta con
  una clave derivada de servidor+usuario (hash, sin contraseña y sin
  guardar el servidor ni el usuario en claro), para no rehacerla al
  volver a entrar. `session_cleanup` no la borra a propósito.
- Modo demo con categorías ocultables y un canal en dos categorías,
  para capturas antes/después.

## Criterios de éxito

- Ocultar/mostrar desde el panel actualiza selector, rejilla y marca
  al momento, y persiste por cuenta entre sesiones.
- Favoritos, Vistos hace poco y búsqueda encuentran canales de
  categorías ocultas.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
- Capturas antes/después de Directo con la marca y el panel.
