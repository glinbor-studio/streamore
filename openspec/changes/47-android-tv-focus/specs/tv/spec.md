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

## Requirement: Directional focus in browsing

The wide shell, Live, Movies and Series SHALL be fully navigable
with D-pad/arrows, OK and back: a sensible initial focus, entry to
each section on its first card, a clearly visible focus, focus
zones (rail, search and categories, rows and grid) that remember
their last position, scrolling that follows the focus, and
predictable back behaviour. Movie and series details SHALL open
with focus on Play, walk their actions, seasons and episodes with
the remote, and return focus to the card they were opened from.
Hidden shell sections SHALL stay out of the focus traversal, and
touch and mouse navigation SHALL NOT change.

### Scenario: remote-only walk

- **WHEN** the user moves with the D-pad from the rail into Live,
  Movies or Series, across cards, opens a detail and presses back
- **THEN** the focus is always visible, the detail starts on Play,
  back restores the card it was opened from, back from the content
  returns to the rail, moving right again restores the last card,
  and back on the rail leaves the app
