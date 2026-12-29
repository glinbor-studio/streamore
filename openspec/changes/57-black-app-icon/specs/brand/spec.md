# Brand

## Requirement: icon with the colors of the app

The app icon and the Android TV banner SHALL use the accent, background
and text colors of the theme. Every committed copy SHALL come from the
same drawing.

### Scenario: accent change

- **WHEN** the accent of the theme changes and an icon is not regenerated
- **THEN** a test fails and names the outdated file

## Requirement: icon visible on black

The background of the icon SHALL go from gray to black, so its shape can
be told apart on a black wallpaper.

### Scenario: round launcher

- **WHEN** the launcher cuts the icon as a circle
- **THEN** the whole triangle is inside it
