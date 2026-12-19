## ADDED Requirements

### Requirement: Favourite and recent channels
Each channel card SHALL offer a star. Starred channels SHALL appear in a "Favoritos" row and the last twelve watched in a "Vistos hace poco" row while no filter is active. Both SHALL be stored on the device and removed on sign-out.

#### Scenario: Starring a channel
- **WHEN** the user taps the star on "Gol TV"
- **THEN** "Gol TV" appears in "Favoritos" and stays there after a restart

### Requirement: Sports first
Sports categories SHALL be listed before the others in the live category panel.

### Requirement: One card per channel
Copies of a channel in different qualities SHALL share one card. A tap SHALL play the best copy, and a long press SHALL list every copy.
