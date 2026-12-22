# Player

## Requirement: channel zapping in live playback
The live player SHALL offer previous/next channel buttons that walk
the list the user entered from (filtered grid, Favourites or
Recents), in visible order, wrapping around at both ends. A list
button in the bottom bar SHALL open a side panel in the app selector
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
