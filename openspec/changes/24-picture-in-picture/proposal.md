# 24 · Picture-in-picture on Android

## Why
Watching a video and needing to answer a message means leaving the app
and losing the picture: the system back button, the home gesture or an
accidental tap on the navigation bar all take the video away. Android
has a system picture-in-picture window for exactly this, and the player
(media_kit/mpv rendering into a Flutter texture) can keep playing in it
because the whole activity shrinks into the floating window.

## What changes
1. Android only: a picture-in-picture button at the right end of the
   mobile player's bottom button bar (the YouTube-style icon), which
   puts the playing video in the system floating window. Tapping the
   window brings the app back full-screen; the system close button
   dismisses it.
2. While a video is playing, leaving the app (home, recents, answering
   a message) or pressing the system back button enters
   picture-in-picture instead of stopping the picture. When paused, or
   when the device does not support it, back leaves the player as
   today. The in-player back arrow still exits the player on purpose.
3. The floating window uses the video's own aspect ratio, clamped to
   the range Android accepts, and shows the video without the player
   controls; controls return when the window expands again.
4. Native side: `supportsPictureInPicture` and `resizeableActivity`
   on the main activity (its `configChanges` already covers the PiP
   resize, so playback is not recreated), plus a small method channel
   in `MainActivity` for entering PiP, arming auto-enter
   (`onUserLeaveHint`, and `setAutoEnterEnabled` on Android 12+) and
   reporting mode changes back to Dart.

## Out of scope
- Windows: there is no system picture-in-picture for a normal app
  window; the desktop player keeps its window/full-screen controls.
- Play/pause remote actions inside the PiP window; tapping it expands
  the app, where the normal controls are.
- Background audio-only playback when the PiP window is dismissed.
