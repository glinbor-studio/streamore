# Catalog

## Requirement: full EPG guide grid in Live

Live SHALL offer a "Canales | Guía" selector. "Canales" SHALL keep
the current channel view unchanged and "Guía" SHALL show a grid
with one channel per row and time on the horizontal axis, with a
visible window of two hours that scrolls through time, a now line,
and the current programme distinguished from past and future ones.
The grid SHALL work on Android TV, Windows and mobile, in both
landscape and portrait. It SHALL be built from the guide already
downloaded for the channel cards and the player, with no new
downloads, and it SHALL virtualize rows and blocks so only what is
visible is built.

### Scenario: opening the guide

- **WHEN** "Guía" is picked in the selector in Live
- **THEN** the grid shows the channels with their programmes around
  now, the now line visible with some of the past beside it, and
  "Canales" brings the channel view back unchanged

### Scenario: hundreds of channels

- **WHEN** the provider offers hundreds of channels with a guide
- **THEN** scrolling the grid and moving the remote focus only
  build the visible rows and blocks

## Requirement: time jumps and day label

The grid SHALL offer "Ahora", "Esta noche" and "Mañana" jumps:
"Ahora" returns to the current time, "Esta noche" goes to today at
21:00 local time and "Mañana" to tomorrow at 08:00 local time. The
visible day SHALL be labelled in Spanish, like "Hoy · viernes 25
dic" for today and "Mañana · sábado 26 dic" for tomorrow.

### Scenario: tonight and tomorrow jumps

- **WHEN** "Esta noche" is picked and then "Mañana"
- **THEN** the window moves to today at 21:00 and then to tomorrow
  at 08:00, with the day label following the visible day

### Scenario: jumping after midnight

- **WHEN** it is past midnight and "Mañana" is picked
- **THEN** the window moves to 08:00 of the next day, not of the
  day that has just started

## Requirement: remote focus with memory and programme sheet

With a remote, focus SHALL move through the grid channel by
channel and programme by programme, and SHALL remember where it
was when coming back from playback or from the programme sheet.
Picking a programme SHALL open its sheet with title, time range,
duration and synopsis when the guide carries one, and the sheet
SHALL let the channel be played from there.

### Scenario: back from playback

- **WHEN** a channel is played from the grid and playback ends
- **THEN** focus is back on the programme it left from

### Scenario: programme sheet

- **WHEN** a programme is picked in the grid
- **THEN** its sheet shows title, time range, duration and
  synopsis when available, with a way to play the channel

## Requirement: channels without a guide

A channel with no programmes in the guide SHALL show "Sin guía" in
its row instead of a broken gap. When no channel has a guide at
all, the grid SHALL show an empty state explaining it instead of a
blank grid. Programmes with an invalid duration, exact duplicates
and overlaps between programmes of one channel SHALL NOT break the
row: the first programme wins and the next is clipped to its end
or dropped.

### Scenario: some channels have no guide

- **WHEN** only some channels appear in the guide
- **THEN** the others show "Sin guía" in their rows and the rest of
  the grid works as usual

### Scenario: no guide at all

- **WHEN** no channel has programmes in the guide
- **THEN** an empty state explains there is no guide, instead of a
  blank grid
