# Restore the working /apk workflow with direct download

## Why
The `pr-apk.yml` that landed on `main` is not the one from PR #127: it reads
`secrets.ANDROID_STORE_PASSWORD` (which does not exist; Release uses
`ANDROID_KEYSTORE_PASSWORD`), writes `upload-keystore.jks`, uses a
`TMDB_API_KEY` dart-define, builds a single APK without `--split-per-abi`,
posts a new comment every run and never reports failures. Signing fails
with "keystore password was incorrect" and no APK is produced.

## What changes
- Restore the workflow that produced a signed APK in PR #126 (Release
  values: `ANDROID_*` secrets, `release.jks` + `android/key.properties`,
  `TMDB_READ_TOKEN`, release certificate check, `Streamore PR<number>`
  label, collaborator-only guard, open-PR/fork refusal).
- On top of it, only what PR #127 intended: publish the APKs as assets of
  a per-PR prerelease `pr-<number>` (recreated on every `/apk`), answer
  with a single marker-updated comment showing a «Descargar APK PR
  <number>» badge button linking straight to the arm64 `.apk` asset, and
  report failures in that same comment.
