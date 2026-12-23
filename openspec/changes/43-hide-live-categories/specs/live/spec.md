# Live

## Requirement: hiding live categories

The Live category picker SHALL offer «Elegir qué categorías se ven» at the end
of its list, opening a panel with a category search box, one switch
per category and a «Mostrar todas» action. A hidden category SHALL
disappear from the picker and its channels SHALL leave «Todos los
canales». While any category is hidden, a discreet «N categorías
ocultas» note SHALL show next to the picker. Hiding the selected
category SHALL return the filter to «Todas»; hiding every category
SHALL show an empty state with a «Mostrar todas» action.

### Scenario: hiding a category cleans the grid

- **WHEN** the user switches a category off in the panel
- **THEN** the category leaves the picker, its channels leave «Todos
  los canales» and the hidden-count note appears

### Scenario: every category hidden

- **WHEN** the user hides all categories
- **THEN** Live shows an empty state whose «Mostrar todas» action
  brings every category back

## Requirement: hiding never blocks a channel

Favourites, Recents and search SHALL keep finding channels whose
categories are hidden. A channel in several categories SHALL stay
visible while at least one of its categories is visible, and a
channel without categories SHALL always stay visible. Hiding SHALL
not change zapping, the EPG or the player.

### Scenario: multi-category channel

- **WHEN** a channel belongs to Deportes and Internacional and only
  Internacional is hidden
- **THEN** the channel still shows in «Todos los canales» and under
  Deportes

### Scenario: search finds hidden channels

- **WHEN** the user searches for a channel of a hidden category
- **THEN** the channel appears in the results

## Requirement: hidden categories persist per account

The hidden selection SHALL be stored per account/source by category
id, SHALL survive signing out and back in with the same account, and
SHALL NOT store the password. New provider categories SHALL start
visible and stored ids that no longer exist SHALL be cleaned up.

### Scenario: back into the same account

- **WHEN** the user signs out and signs back in with the same account
- **THEN** the same categories are still hidden, and another account
  keeps its own selection
