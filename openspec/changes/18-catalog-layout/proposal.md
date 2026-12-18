# 18 · Catalog layout: rows, grid and pinned filters

## Why
With "Seguir viendo" and "Tendencias" above the grid, Películas and Series pushed the full catalog far down on phones, the TMDB credit read like the grid's title, row cards did not match the grid (140 px fixed vs. the grid's columns) and, beside the navigation rail, the grid sized its columns from the whole window.

## What changes
1. Poster grids take their column width from the content area (`PosterGrid`), not the window.
2. Rows (`PosterRow`) use the same card width and height as the grid, and trending cards show year and rating.
3. The TMDB credit (logo + info) sits on the "Tendencias" title line.
4. The grid gets a title: "Todas las películas / Todas las series · N", the picked category, or "Resultados · N" while searching.
5. Search field and category chips stay pinned while scrolling.

## Out of scope
Grouping 4K/HD copies and cleaning provider titles (own change), hero banner, compact rail, medium-priority review items.
