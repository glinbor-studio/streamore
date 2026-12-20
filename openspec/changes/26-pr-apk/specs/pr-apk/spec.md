# PR test APK

## Requirement: signed test APK for a pull request
The repository SHALL provide a manually dispatched workflow that, given a
pull request number from this repository, builds the Android release APK
signed with the same key as the Release workflow and uploads it as a
downloadable artifact named with the PR number and a sanitized slug of the
PR title (for example `streamore-pr118-picture-in-picture.apk`).

### Scenario: testing Picture-in-Picture before merging
- WHEN the workflow is dispatched with PR 118
- THEN the run produces an artifact containing
  `streamore-pr118-...-arm64.apk` signed with the release certificate
- AND installing it over the release build keeps the app data

### Scenario: fork pull request
- WHEN the workflow is dispatched with a PR whose head is in a fork
- THEN the run fails before building, so signing secrets are never exposed
  to fork code
