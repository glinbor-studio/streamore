# Player

## Requirement: automatic source failover in live TV
When the playing copy of a live channel fails, the player SHALL
try the next untried copy of the same channel on its own, in trial
order (starting copy, remembered copy after a manual pick, then
best quality first), showing a brief non-blocking notice naming
the quality being tried. The search SHALL stop after 6 openings
or 90 seconds without a stable copy, never retrying a copy as the
next one, and then show the error with its retry. Retrying and
zapping SHALL restart the search.

### Scenario: the starting copy does not load
- **WHEN** the starting copy reports a 404, a format error or a
  401/403, or shows no first frame in 8 seconds (15 while its
  buffer advances; 10 for later copies)
- **THEN** the player opens the next copy and shows «Probando
  otra fuente · <quality>» for 4 seconds over the controls

### Scenario: a transient connection error
- **WHEN** the playing copy reports a connection error
- **THEN** the player reopens the same copy once, and only moves
  to the next copy if it fails again before its position advances
  2 seconds

### Scenario: a frozen stream
- **WHEN** buffering holds the position still for 12 seconds
- **THEN** the player reopens the same copy once; a second freeze,
  or a third freeze within 5 minutes, moves to the next copy

### Scenario: every copy fails
- **WHEN** the attempt or time budget runs out
- **THEN** the player shows the error with a retry that restarts
  the trial order

## Requirement: pause, background and PiP do not trigger failover
Pausing or backgrounding SHALL suspend the failover timers, and
resuming SHALL grant 10 seconds of grace before any deadline
fires. An error received while paused or backgrounded SHALL be
applied on resume. In picture-in-picture the failover SHALL keep
working without showing the notice.

### Scenario: the user pauses a buffering channel
- **WHEN** the user pauses and resumes minutes later
- **THEN** no copy change happens for the pause itself, and the
  stream gets its grace to come back

## Requirement: the stable copy is remembered per channel group
A copy that plays stably for 30 seconds SHALL be remembered for
its channel group for 30 days (at most 100 groups, ids only, no
URLs). The live card representative, quality chip and copy
selector SHALL follow the remembered copy, and a manual pick
SHALL lead the trial order and become the remembered copy once
stable. A remembered copy that fails SHALL be forgotten.

### Scenario: returning to a channel
- **WHEN** the user opens a channel whose remembered copy is not
  the best one
- **THEN** the card chip shows the remembered quality, the
  selector checks it, and playback starts from it

### Scenario: the remembered copy died
- **WHEN** the remembered copy fails and another copy takes over
- **THEN** the memory is dropped and the next stable copy is
  remembered instead
