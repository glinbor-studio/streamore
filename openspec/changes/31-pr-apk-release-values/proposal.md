# PR APK values copied from the Release workflow

## Why
Change 30 aligned the shape of `pr-apk.yml` with `release.yml`, but three
values still diverged from the Release workflow on `main`, so `/apk` builds
could not match a release build: Flutter was pinned to a fixed
`FLUTTER_VERSION` instead of `channel: stable`, `EXPECTED_CERT_SHA256` was
not the release signing certificate fingerprint, and the TMDB dart-define
used `TMDB_ACCESS_TOKEN` instead of `TMDB_READ_TOKEN`.

## What changes
- Copy the exact values from `release.yml`: `channel: stable` with no pinned
  Flutter version, the release `EXPECTED_CERT_SHA256`, and
  `--dart-define=TMDB_READ_TOKEN=$TMDB_READ_TOKEN` from the
  `TMDB_READ_TOKEN` secret.
- Also match the Release Android job for the JDK Gradle cache and the
  signing-certificate check (`apksigner verify --print-certs --verbose`,
  generic `certificate SHA-256 digest:` grep, 64-hex digest extraction).
- Keep the PR-specific parts: exact `/apk` comment, collaborator-only guard,
  open-PR and fork refusal, `ANDROID_*` signing secrets, launcher label
  `Streamore PR<number>`, `flutter build apk --release --split-per-abi`, and
  one updated PR comment with the download link.
