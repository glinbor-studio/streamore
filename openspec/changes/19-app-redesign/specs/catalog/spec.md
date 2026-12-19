## ADDED Requirements

### Requirement: One card per title
Copies of one title that differ only in quality SHALL share one card with a clean title and the best copy's quality badge.

#### Scenario: Film in 4K and HD
- **WHEN** the catalog has "Wicked (2024) 4K" and "Wicked (2024)"
- **THEN** one card "Wicked" with badge "4K" is shown, and its page offers "4K" and "Estándar"

### Requirement: Section home
With no category or search, Películas and Series SHALL show rows, with no featured banner, ("Seguir viendo", "Tendencias", "Recién añadidas", one per non-empty category), each with "Ver todo".

#### Scenario: Ver todo on a category row
- **WHEN** the user taps "Ver todo" on the "Acción" row
- **THEN** the grid shows only that category, and the cross on the category button brings the home back

### Requirement: Category button and panel
Películas, Series and TV en directo SHALL filter by category through one button beside the search field instead of a chip strip. The button SHALL open a panel listing every category in a grid, with a search box. While a category is chosen the button SHALL show its name and a cross that clears it; while "Ver todo" shows the whole catalog it SHALL read "Todas".

#### Scenario: Choosing a category
- **WHEN** the user opens "Categorías" and types "dep"
- **THEN** only categories containing "dep" are listed, and picking one shows it on the button with a cross

### Requirement: Numbered trending cards
Each card of the "Tendencias" row SHALL show its place in the weekly list.

### Requirement: Short synopsis
The detail synopsis SHALL show at most three lines until the user taps "Más".
