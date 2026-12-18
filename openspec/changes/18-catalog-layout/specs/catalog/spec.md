## ADDED Requirements

### Requirement: Rows line up with the grid
Poster rows above a catalog grid SHALL use the same card width and height as the grid in the same space, and the grid SHALL size its columns from the width it is given.

#### Scenario: Wide window with a navigation rail
- **WHEN** Películas is shown beside the navigation rail
- **THEN** grid columns follow the content width and "Tendencias" cards are as wide as grid cards

### Requirement: Grid title
The catalog grid SHALL have a title naming what it shows and how many titles it holds.

#### Scenario: Whole catalog
- **WHEN** no search or category is active
- **THEN** the title reads "Todas las películas · N" (or "Todas las series · N")

### Requirement: Pinned filters
The search field and category chips SHALL stay visible while the catalog scrolls.
