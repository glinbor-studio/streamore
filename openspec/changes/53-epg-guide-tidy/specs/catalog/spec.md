# Catalog

## Requirement: guide window and now marker

The guide SHALL open at the current half hour, with earlier programmes
reachable by scrolling back. Now SHALL be marked over the time axis and
by the progress of each current programme, with nothing drawn across
the titles. A programme that starts before the visible window SHALL
keep its title readable at the edge.

### Scenario: a film under way

- **WHEN** the guide opens and a film started an hour ago
- **THEN** its title shows complete at the left edge while it fits

## Requirement: channel without a logo in portrait

Where the channel column only fits the logo, a channel with no logo,
or whose logo fails to load, SHALL show its name instead.

### Scenario: broken logo

- **WHEN** the logo of a channel fails to load in portrait
- **THEN** the cell shows the channel name

## Requirement: day label and jumps

The day label SHALL show the visible day without a time, on the same
line as the jumps when the width allows it. "Esta noche" SHALL only be
offered before 21:00 local time.

### Scenario: late evening

- **WHEN** it is past 21:00
- **THEN** only "Ahora" and "Mañana" are offered, until midnight
