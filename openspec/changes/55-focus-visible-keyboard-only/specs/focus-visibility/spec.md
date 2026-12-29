# Focus visibility

## Requirement: the focus ring follows the input method

The focus ring SHALL be shown only while the last navigation input was
directional keys, Tab or a television remote. It SHALL stay hidden for
touch and mouse, including the initial focus of a screen. On a
television it SHALL be shown from the start.

### Scenario: movie detail on a phone

- WHEN the detail opens and «Reproducir» takes the initial focus
- THEN no ring is drawn around it

### Scenario: switching to arrows on Windows

- WHEN the user presses an arrow key or Tab after using the mouse
- THEN the ring appears on the focused element
- WHEN the user clicks again
- THEN the ring disappears
