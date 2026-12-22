# Player

## Requirement: pause and resume inside the floating window
Tapping the Android picture-in-picture window SHALL show, beside the
system controls (settings top-left, close top-right, expand
bottom-right), one centred action: pause while playing and play
while paused. Tapping it SHALL pause or resume playback without
leaving the floating window, and its icon SHALL follow the playback
state, including while the window is already floating.

### Scenario: pause from the floating window
- **WHEN** the user taps the centred button while a video plays in
  the floating window
- **THEN** playback pauses, the window stays floating and the
  button becomes play

### Scenario: resume from the floating window
- **WHEN** the user taps the centred button while paused in the
  floating window
- **THEN** playback resumes and the button becomes pause
