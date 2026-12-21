# Direct APK download button on the PR

## Why
`/apk` works, but the result comment links to the Actions run and the APK
sits inside a ZIP artifact: on the phone that means opening the run,
downloading the ZIP, unzipping it and picking the right file. Guillermo
asked for a «Descargar APK PR X» button in the PR comment that downloads
the APK itself in one tap.

## What changes
- `pr-apk.yml` no longer uploads an Actions artifact. After the signing
  check it publishes both APKs as assets of a per-PR prerelease tagged
  `pr-<number>` (recreated on every `/apk`, so the tag points at the tested
  commit and only the latest APKs remain; the tag does not match `v*`, so
  the Release workflow does not run). This needs `contents: write`.
- The result comment shows a «Descargar APK PR <number>» button linking
  straight to the arm64 `.apk` asset, plus links to the armv7 asset and to
  the prerelease. It also fixes two cosmetic bugs in the old text: the
  literal `Streamore PR${prNumber}` and the wrong APK file name.
- Everything else stays: exact `/apk` comment, collaborator-only guard,
  open-PR and fork refusal, `ANDROID_*` signing secrets, launcher label
  `Streamore PR<number>`, and the Release values copied in change 31.
