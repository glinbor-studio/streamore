# Player

## Requirement: channel zapping in live playback
The live player SHALL offer previous/next channel buttons that walk
the list the user entered from (filtered grid, Favourites or
Recents), in visible order, wrapping around at both ends. A list
button at the top right, apart from the playback buttons, SHALL open a side panel in the app selector
style (blue, bordered cards, check on the current channel) with
logo, clean name and quality; tapping a channel SHALL switch to it
without leaving the player. Zapping SHALL mark the channel in
Recents. The PiP window and the desktop controls SHALL zap the same
way.

### Scenario: zap to the next channel
- **WHEN** the user taps next while watching a channel
- **THEN** the following channel of the source list plays, wrapping
  to the first after the last

### Scenario: pick a channel from the panel
- **WHEN** the user opens the channel list and taps another channel
- **THEN** that channel plays and the panel closes

## Requirement: track buttons only with a choice
The audio and subtitle buttons SHALL only show when the playing
media offers more than one track of that kind, in live TV, movies
and episodes alike. With no track or a single one they SHALL be
hidden, not greyed out. The EN DIRECTO badge stays as it is.

### Scenario: single audio track
- **WHEN** a channel or film carries one audio track and no subtitles
- **THEN** neither track button shows in the bottom bar
