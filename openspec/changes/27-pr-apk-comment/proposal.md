# PR APK by comment

## Why
The manual workflow from change 26 works but is awkward: it lives away from the pull request being tested. Guillermo wants to request a test APK from the PR itself.

## What changes
- Replace the `workflow_dispatch` trigger of `pr-apk.yml` with an `issue_comment` trigger: commenting exactly `/apk` on a pull request builds its signed test APK.
- Only comments from users with write access (OWNER, MEMBER or COLLABORATOR association) trigger a build, and fork PRs are still refused, so the release signing key is never exposed to untrusted code.
- The workflow publishes or updates a single comment on the PR with the artifact download link, the APK file name and the commit built.
- Signing, app label (`Streamore PR<number>`) and APK naming stay as in change 26.
