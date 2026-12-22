# UI

## Requirement: one selector look

Every option picker — categories, sorting, channel quality, audio and
subtitle tracks, library menus — SHALL present its options as bordered cards
on the navy surface, with the option in use tinted with the accent, bordered
in the accent and marked with a check. No picker SHALL open on a black or
default Material surface.

### Scenario: picking a channel quality

- WHEN the user opens the quality selector of a channel with copies
- THEN the sheet is navy like Categorías, each copy is a bordered card, and
  the best copy is checked

### Scenario: sorting a library folder

- WHEN the user opens Ordenar
- THEN the current order is the checked card, with no radio icons
