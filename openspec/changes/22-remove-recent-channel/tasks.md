# Tasks
1. [x] Document the change in `openspec/changes/22-remove-recent-channel`
2. [x] Tests first: removing a recent channel in the domain, the X button
       in the recent row removing and persisting, and undo restoring it
3. [x] Domain: `withoutRecent` (and restoring a recent list) in
       `ChannelPrefs`, exposed through `ChannelPrefsNotifier`
4. [x] Presentation: remove button on `ChannelCard`, wired only in the
       «Vistos hace poco» row, with the undo snackbar
5. [ ] Verify `flutter analyze --fatal-infos` and `flutter test` (CI)
6. [ ] Open PR and merge after owner confirmation
