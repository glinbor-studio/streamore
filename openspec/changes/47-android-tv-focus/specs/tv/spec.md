# Android TV

## Requirement: TV launcher presence

The single universal APK SHALL declare a leanback launcher entry and
a 320×180 TV banner, with leanback and touchscreen features not
required, so the same package installs on phones and televisions and
appears in the TV launcher.

### Scenario: sideload on a television

- **WHEN** the APK is installed on Android TV or Fire TV
- **THEN** Streamore appears in the TV launcher with its banner and
  opens from there, and the same APK still installs on a phone

## Requirement: Directional focus in shell and Live

The wide shell and Live SHALL be fully navigable with D-pad/arrows,
OK and back: a sensible initial focus, a clearly visible focus,
focus zones (rail, search and categories, grid) that remember their
last position, scrolling that follows the focus, and predictable
back behaviour. Hidden shell sections SHALL stay out of the focus
traversal, and touch and mouse navigation SHALL NOT change.

### Scenario: remote-only walk

- **WHEN** the user moves with the D-pad from the rail into Live,
  across channel cards, and presses back
- **THEN** the focus is always visible, back returns to the rail,
  moving right again restores the last card, and back on the rail
  leaves the app
