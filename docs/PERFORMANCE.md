# Performance baseline

This document describes how to collect the local performance baseline for Streamora. It is a manual, opt-in procedure: the app has no analytics, telemetry or remote reporting.

## Requirements

- Flutter stable.
- Profile mode on a real Android device, the Android emulator with the existing emulator flag, and a Windows build.
- DevTools Timeline available.
- The same synthetic fixture and scripted navigation on every run. Demo Mode is preferred because it has no network dependency.

## Build

```bash
flutter run --profile --dart-define=streamora.perf=true
```

Without the flag, `perfMark` is a no-op and no marks are emitted.

## Marks

| Mark | Meaning |
|------|---------|
| `streamora.process.start` | binding initialized, before MediaKit |
| `streamora.mediacit.ready` | MediaKit initialized, before `runApp` |
| `streamora.first.frame` | first app frame rendered |
| `streamora.session.restored` | stored session read, before the provider is asked |
| `streamora.home.ready` | auth guard first allows the home shell |
| `streamora.catalog.saved.<section>` | list served from disk |
| `streamora.catalog.downloaded.<section>` | list downloaded from the provider (Xtream only) |

The player's time-to-first-frame is not instrumented in this wave; measure it manually from `open()` to the first rendered frame if needed.

## Procedure

1. Start the app in profile mode with the flag.
2. Open DevTools Timeline and record a launch with Demo Mode.
3. Repeat the same launch five times.
4. For each run record: mark-to-mark durations for startup, `/splash` → home, and time to first useful frame (grid interactive).
5. Add frame metrics while scrolling a 10k-item catalog: frames over 16 ms (8 ms at 120 Hz), decoded image bytes (`imageCache.currentSizeBytes`) and visible gradient fallbacks after a warm pass.
6. Record median and p95 for each metric, per platform.

## Rules

- Store only numeric aggregates. Never record provider URLs, credentials, `license.json` content or full request headers.
- Separate local timing from provider network time; a remote session check can dominate the result.
- Re-run the screenshot suite after any change to `Artwork` or the shell and require byte-identical output.
