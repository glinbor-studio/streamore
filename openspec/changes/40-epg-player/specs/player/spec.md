# Player

## Requirement: current programme next to EN DIRECTO
The live player SHALL show «Ahora: programme · hasta HH:MM» in local
time next to the EN DIRECTO badge, with a thin progress bar under it
when the bar has room, updating as channels zap and as time passes.
The badge itself stays as it is. A channel with no guide data SHALL
show only the badge. Guide loading SHALL never block or delay
playback.

### Scenario: channel with guide data
- **WHEN** the guide has a programme running now for the channel
- **THEN** its title, end time and elapsed fraction show next to
  EN DIRECTO

### Scenario: zapping updates the line
- **WHEN** the user zaps to another channel
- **THEN** the line shows that channel's current programme

### Scenario: slow or failing guide
- **WHEN** the guide is slow or fails to load
- **THEN** playback starts anyway and the badge shows on its own
  until a guide arrives

## Requirement: guide panel
An info button at the top right, left of the channel list button,
SHALL open a guide panel with the current programme (checked, with
progress), the next one, their descriptions and the upcoming
programmes, as rows in the app selector style (blue, bordered cards,
check on the current one). A channel with no guide data SHALL show
an empty-state row instead.

### Scenario: open the guide
- **WHEN** the user taps the info button while watching a channel
  with guide data
- **THEN** the panel lists now, next and upcoming programmes with
  the current one checked

## Requirement: current programme in the channel list
Each row of the channel list SHALL show the channel's current
programme as «HH:MM–HH:MM · Title». The height of that line SHALL
always be reserved so rows do not jump when the guide arrives.

### Scenario: open the channel list
- **WHEN** the user opens the channel list with guide data loaded
- **THEN** every row with guide data shows its current programme

## Requirement: guide source and short EPG fallback
The player guide SHALL come from the XMLTV guide indexed by
`epg_channel_id`, trying every copy of the channel, best quality
first. When the XMLTV guide has no programme running for the
current channel, the player SHALL fall back to that channel's
`get_short_epg`, one request for the watched channel only.

### Scenario: channel missing from the XMLTV guide
- **WHEN** the XMLTV guide has nothing running for the watched
  channel but `get_short_epg` does
- **THEN** the line and the panel show the short EPG programmes
