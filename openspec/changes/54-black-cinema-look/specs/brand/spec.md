# Brand

## Requirement: neutral identity

Replaces "Navy and cyan identity". Backgrounds and surfaces SHALL be
near-black neutral greys. The main button and the selected option SHALL
use the white fill with dark text. The blue accent SHALL be kept for
progress, links, status icons, focus and the logo.

### Scenario: main button

- **WHEN** a detail page shows its main button
- **THEN** it is white with dark text and its contrast is 4.5:1 or more

### Scenario: outlined button

- **WHEN** an outlined button sits on the background or on a surface
- **THEN** its border has a contrast of 3:1 or more

## Requirement: shared corners and typeface

Corners SHALL come from the shared radii and text SHALL use Archivo,
bundled with the app so it does not depend on the network.

### Scenario: button family

- **WHEN** filled, outlined and icon buttons share a row
- **THEN** they all have the same corner radius
