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

## Requirement: Directional focus in library, login and search

My List SHALL walk folders and titles with the D-pad, with visible
focus, zone memory, folder and title options on the remote menu
key, and back closing a folder onto its tile. Login and search
SHALL be navigable with the on-screen keyboard: the Xtream/M3U
selector, fields and sign-in button are reachable, arrows never
stay trapped in a text field, and pasting a long M3U URL keeps
working.

### Scenario: sign in and open My List with the remote

- **WHEN** the user picks M3U with OK, moves down through the URL
  fields to sign in, later opens My List from the rail, enters a
  folder, opens a title's options with the menu key and goes back
- **THEN** focus is always visible, text fields let the arrows
  leave, the folder opens on its first title, and back restores
  the folder tile and then the rail

## Requirement: Player remote control

The player SHALL answer the television remote: OK toggles pause
and the controls, channel up/down and media keys zap in live TV
and change episode in series, left/right seek in VOD and zap in
live TV, up opens the guide and down the channel list in live TV
(volume in VOD), and the menu key opens player options where
audio and subtitle tracks are reachable when there is more than
one track. Back SHALL leave the player restoring focus to the
origin card, without floating the window on a television. A media
session with title metadata and play/pause/stop/previous/next/
seek SHALL be published, and the screen SHALL stay on while
playing. Phone picture-in-picture SHALL NOT change.

### Scenario: watch live TV with the remote

- **WHEN** the user presses OK, channel up, up for the guide, the
  menu key for options and back
- **THEN** playback pauses with the controls shown, the next
  channel plays with its name confirmed on screen, the guide and
  options open with visible focus, and back returns to the card
  the player was opened from
