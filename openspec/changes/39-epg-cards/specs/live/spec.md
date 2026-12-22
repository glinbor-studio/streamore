# Live

## Requirement: current programme on channel cards
Each channel card (grid, Favourites and Recents alike) SHALL show the
current programme as a second line «HH:MM–HH:MM · Title» in local
time with a thin progress bar under it. Only the current programme
shows, not the next one. The height of that area SHALL always be
reserved, with or without guide data, so the layout never jumps when
the guide arrives. A channel with no guide data SHALL show that area
empty.

### Scenario: channel with guide data
- **WHEN** the XMLTV guide has a programme running now for a channel
- **THEN** its card shows the time range, the title and the elapsed
  fraction as a progress bar

### Scenario: channel without guide data
- **WHEN** the guide has nothing for a channel, or the guide failed
- **THEN** the card keeps the same height with that area empty

## Requirement: guide loading never blocks the grid
Entering Live SHALL start one XMLTV download alongside the channels,
indexed by `epg_channel_id`, without blocking the grid and without
per-card requests. The guide SHALL refresh every 45 minutes and the
progress SHALL repaint every minute. A failed download SHALL leave
the cards without the programme line and retry later.

### Scenario: slow or failing guide
- **WHEN** the XMLTV download is slow or fails
- **THEN** the channel grid still paints and works, with the
  programme area empty until a guide arrives
