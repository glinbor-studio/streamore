# Player

## Requirement: picture-in-picture on Android
On Android devices that support it, the mobile player SHALL offer a
picture-in-picture button in its bottom button bar that moves the
playing video into the system floating window, sized with the video's
aspect ratio clamped to the range Android accepts (between 1:2.39 and
2.39:1, defaulting to 16:9 while the size is unknown). Inside the
floating window the video SHALL play without the player controls, and
expanding the window SHALL restore the full player with its controls.

### Scenario: button enters the floating window
- **WHEN** the user taps the picture-in-picture button while a video
  plays on a supporting Android device
- **THEN** the video continues in the floating window over other apps,
  and tapping the window returns to the full player

### Scenario: unsupported device
- **WHEN** the device has no picture-in-picture support
- **THEN** playback continues full-screen and the user is told the
  floating window is not available

## Requirement: leaving while playing keeps the picture
While a video is playing on Android, leaving the app (home, recents)
or pressing the system back button SHALL enter picture-in-picture
instead of discarding the picture. When playback is paused, back
SHALL leave the player as before, and the in-player back arrow SHALL
always exit the player. On Windows nothing changes.

### Scenario: back while playing
- **WHEN** the user presses the system back button while a video plays
- **THEN** the video moves to the floating window instead of closing

### Scenario: back while paused
- **WHEN** the user presses the system back button while paused
- **THEN** the player closes and returns to the previous screen
