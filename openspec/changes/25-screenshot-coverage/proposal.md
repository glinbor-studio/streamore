# 25 · Screenshot fixtures cover the screens that were escaping

## Why
The before/after comment from change 23 only shows what the screenshot
tests render. An audit found whole screens and states missing: series
detail, downloads, real player controls, search, category picker,
catalog loading/error/empty, trending, login error, sign-out dialog,
the undo snackbar, and seeded rows (live favorites/recents) that came
out empty and therefore identical to `main`, hiding real changes.

## What changes
Only `test/screenshots/screenshots_test.dart` fixtures and shots:
1. The common fixture seeds channel favorites and recents, watched
   episodes, episode progress, a fake trending source, a fake download
   manager and a library containing Sintel, so live rows, trending,
   continue watching and the movie detail "En Mi lista" state render.
2. New shots: series detail (watched and in-progress episodes),
   search with results and without, category picker sheet and grid,
   downloads (completed, downloading, queued, and empty), catalog
   loading/error/empty for movies, series and live, trending skeleton,
   login error, sign-out dialog, undo snackbar, and player control
   bars for mobile and desktop over the fake video.

## Limitations
- The real player controls are media_kit widgets driven by a live
  `VideoState`; they cannot render in a widget test without a player.
  The desktop shot reuses the real theme button bars (custom buttons)
  with static substitutes for media_kit's own buttons, and the mobile
  shot replicates the inline bars with plain widgets. The PiP window
  itself is an Android system window and still needs a device.
- Movie detail has no Continue/progress UI, so progress is shown on
  the continue-watching row and series detail instead.
- Loading shots capture after timed pumps instead of `pumpAndSettle`,
  because the skeleton shimmer never settles.

## Out of scope
- Any app behaviour change; this is test fixtures only.
