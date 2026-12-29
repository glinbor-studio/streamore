# Brand

## Requirement: focus visible from a distance

The element with the keyboard or remote focus SHALL show a light ring,
with a dark line between the ring and the content, and a blue glow
outside when it is a card, a row or a button. The glow SHALL NOT cover
the content or change the layout.

### Scenario: poster

- **WHEN** the remote lands on a poster, whatever its colours
- **THEN** a white ring with a dark line inside surrounds it

### Scenario: white element

- **WHEN** the remote lands on the main button or the selected season
- **THEN** the ring is drawn outside, set apart by the dark line

## Requirement: varied generated artwork

Channels, titles and episodes without an image SHALL use one of the
theme gradients, always the same for the same name. Text on them SHALL
have a contrast of 4.5:1 or more.

### Scenario: consecutive channels

- **WHEN** «Canal 1» to «Canal 8» have no logo
- **THEN** each one has a different colour

## Requirement: Series icon

The Series icon SHALL NOT look like a television, and SHALL be filled
only when selected.

## Requirement: title hierarchy

The title of a detail page SHALL be its largest text, in the heaviest
bundled weight, and larger on wide screens than on phones.

## Requirement: arrows for the mouse

A row that does not fit SHALL show an arrow towards each side with more
content while a mouse is over it. Touch SHALL never show them and keys or
remote SHALL never focus them.

### Scenario: end of the row

- **WHEN** the row reaches its end
- **THEN** the forward arrow disappears

### Scenario: reduced motion

- **WHEN** the system asks for reduced motion
- **THEN** the row moves without an animation
