# Catalog

## Requirement: provider categories as home shelves

With no category or search, Movies and Series SHALL show "Seguir
viendo" when it exists and the TMDB "Tendencias" row as the only
fixed catalog row, followed by one row per non-empty provider
category, in the provider's order and with its readable name, each
with "Ver todo" opening that category. There SHALL NOT be a fixed
"Recién añadidas" row when the provider offers categories holding
titles. Search SHALL NOT change, and "Todas" in the category
picker SHALL open the whole catalog grid from the home rows, with
the cross returning to the rows.

### Scenario: provider offers an estrenos category

- **WHEN** the provider categories are "Estrenos", "Drama" and an
  empty category, with titles in the first two
- **THEN** the home rows after "Tendencias" are "Estrenos" and
  "Drama", in that order, with no "Recién añadidas" row and no row
  for the empty category

### Scenario: todas in the picker opens the whole catalog

- **WHEN** "Todas" is picked in the category picker on the home rows
- **THEN** the grid shows the whole catalog, and the cross on the
  "Todas" button brings the home rows back

### Scenario: see all opens the row category

- **WHEN** "Ver todo" is tapped on a category row
- **THEN** the grid shows only that category's titles

## Requirement: recent row as fallback without categories

When no provider category holds titles (for example an M3U playlist
without groups), Movies and Series SHALL show a single "Recién
añadidas" fallback row so the section is not empty, and its
"Ver todo" SHALL open the whole catalog.

### Scenario: playlist without groups

- **WHEN** the catalog has titles but no categories
- **THEN** the only shelf is "Recién añadidas" and its "Ver todo"
  opens the whole catalog grid
