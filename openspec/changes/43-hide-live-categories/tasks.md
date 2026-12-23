# Tareas

- [x] Dominio: `LiveChannel.categoryIds` con todas las categorías
      (mapper Xtream y demo) y filtrado de Directo que respeta las
      ocultas salvo en búsqueda.
- [x] `HiddenLiveCategories` + repositorio prefs por cuenta (clave
      derivada de servidor+usuario, sin contraseña; sobrevive al
      cierre de sesión; ids inexistentes se limpian).
- [x] Selector Categorías de Directo con «Elegir qué categorías se ven» al
      final y marca «N categorías ocultas» junto al selector.
- [x] Panel azul con buscador, interruptor por categoría y «Mostrar
      todas»; ocultar la seleccionada vuelve a «Todas»; todas
      ocultas, estado vacío con «Mostrar todas».
- [x] Tests de dominio, mapper, repositorio, panel y pantalla;
      capturas antes/después con el panel en demo.
- [ ] PR sin mergear hasta el ok de Guillermo; sin release.
