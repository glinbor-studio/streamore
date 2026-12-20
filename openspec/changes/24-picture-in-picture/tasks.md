# Tasks

1. [x] Domain rules with tests first: PiP aspect ratio clamped to the
   Android range, and when the system back button means PiP instead of
   leaving the player
2. [x] Method channel wrapper with tests: enter, arm auto-enter and
   mode-change callbacks, degrading to "not available" on devices
   without support
3. [x] Native Android: manifest flags and `MainActivity` channel
   (enter, `onUserLeaveHint` auto-enter, Android 12 auto-enter params,
   mode-change callback)
4. [x] Player wiring: button in the mobile bottom bar, auto-enter
   while playing, system back to PiP, controls hidden inside the
   floating window
5. [ ] Real-device check by Guillermo: button, home gesture and back
   while playing, expand from the floating window, close it, and a
   live channel as well as a movie (CI cannot exercise Android PiP)
6. [x] Screenshot fixture: the mobile player's bottom controls render
   in the screenshot tests (Android simulated), so the PR comment
   shows the PiP button before/after. The floating window itself is
   the Android system window and can only be checked on a device
   (task 5)
