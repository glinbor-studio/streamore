# PR test APK

## Why
Some changes (for example Picture-in-Picture) can only be verified on a real
phone, but today the only installable APK comes from a published release.
CI `build-android` compiles a debug APK and discards it, so there is no way
to try a pull request before merging it.

## What
- A manual `PR APK` workflow (`workflow_dispatch`) taking a pull request
  number. It resolves the PR head branch, refuses fork PRs, and builds the
  release APK exactly like the Release workflow: same keystore secrets, same
  signing-certificate check, same TMDB dart-define, split per ABI.
- Because it is signed with the release key, the APK installs over the
  installed app without uninstalling or losing data.
- The arm64 APK is renamed to make clear what is being tested, with the PR
  number and a sanitized slug of the PR title, for example
  `streamore-pr118-picture-in-picture.apk`, and uploaded as a workflow
  artifact with the same name (plus the armv7 build alongside).
- The run summary links the PR and names the artifact to download.

## Non-goals
- No automatic APK on every PR push: building signed APKs is on demand only.
- No GitHub Release, tag or version bump: this is a throwaway test build.
- Windows test builds are out of scope.
