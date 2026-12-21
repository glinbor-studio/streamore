# PR APK aligned with the Release workflow

## Why
Commenting `/apk` triggers `pr-apk.yml`, but the build fails: it asks for
`RELEASE_KEYSTORE_BASE64` / `RELEASE_STORE_PASSWORD` / `RELEASE_KEY_ALIAS` /
`RELEASE_KEY_PASSWORD` secrets that do not exist, builds with Gradle directly
instead of Flutter, and expects a signing certificate that is not the release
one. The Release workflow (`release.yml`) is the one that works.

## What changes
- Rewrite `pr-apk.yml` mirroring the Android job of `release.yml`: same
  `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` /
  `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` secrets, same keystore restore
  into `android/app/release.jks` + `android/key.properties`, same
  `flutter build apk --release --split-per-abi` (with the TMDB dart-define),
  and the same expected signing certificate checked with
  `apksigner verify --print-certs --verbose`.
- Keep the PR-specific parts: exact `/apk` comment, collaborator-only guard,
  open-PR and fork refusal, launcher label `Streamore PR<number>`, APK names
  with PR number and title slug, and one updated PR comment with the download
  link.
