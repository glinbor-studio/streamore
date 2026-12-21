# PR APK trigger condition

## Why
The merged `pr-apk.yml` guards the job with `trim(github.event.comment.body) == '/apk'`, but GitHub Actions expressions have no `trim()` function, so the workflow file is invalid and the `/apk` trigger never runs.

## What changes
- Replace the condition with `github.event.comment.body == '/apk'` in `pr-apk.yml`.
- The comment must be exactly `/apk`, with no surrounding whitespace or extra text.
- Nothing else changes: collaborator guard, fork refusal, signing, app label and artifact naming stay as in changes 26, 27 and 28.
