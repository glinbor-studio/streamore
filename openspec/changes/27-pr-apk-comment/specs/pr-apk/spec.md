# PR APK

## Requirement: build on /apk comment
When a user with write access comments exactly `/apk` on a pull request from this repository, CI SHALL build the signed test APK of the PR head and comment on the PR with the download link. Comments from other users and fork PRs SHALL NOT trigger a signed build.
