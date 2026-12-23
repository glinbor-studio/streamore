# Tareas

- [x] OpenSpec 46 y actualización de la #142 (Películas y Series
      entran en alcance con clasificación por señales fuertes).
- [x] Parser M3U (dominio) con tests: atributos, grupos, relativos,
      codificación, entradas rotas, duplicados, clasificación
      película/episodio/directo y agrupación de series.
- [x] Sesión M3U + almacenamiento seguro con migración desde
      Xtream, restaurar sin pedir la URL y fallo temporal sin borrar
      la sesión; tests de sesión/almacenamiento.
- [x] Repositorio M3U tras `CatalogRepository`: Directo, Películas,
      Series, EPG XMLTV (`url-tvg`/`x-tvg-url` o manual), IDs
      estables; tests de repositorio y EPG.
- [x] Acceso con selector Xtream / Lista M3U y validación previa;
      errores en español sin filtrar la URL; tests de widget.
- [x] Datos demo M3U ficticios y capturas antes/después solo de
      pantallas cambiadas (suite separada si importa código nuevo).
- [ ] PR sin mergear hasta el ok de Guillermo; sin release.
