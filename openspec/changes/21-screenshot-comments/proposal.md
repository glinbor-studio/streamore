# 21 · Screenshots in the pull request comment

## Why
The Screenshots workflow renders the UI on every PR that touches `lib/**`,
but the PNGs only land in the `screenshots` artifact of the run. Reviewing
a visual change means opening Checks, finding the run, downloading a zip
and opening the images locally, so in practice nobody looks at them.

## What changes
1. After rendering, the workflow force-pushes the PNGs as a single commit
   to an orphan branch, `screenshots/pr-<number>`. No binaries ever land
   on the PR branch or on `main`.
2. It posts one comment on the PR with every screen inline, and updates
   that same comment in place on every push (found by an HTML marker), so
   the PR never accumulates screenshot comments.
3. Closing the PR deletes its screenshots branch.
4. The `screenshots` and `brand` artifacts keep being uploaded as before.

## Safety
- Runs on `pull_request`, never `pull_request_target`: fork PRs get a
  read-only token, and the publish/cleanup steps additionally require the
  head branch to live in this repository.
- The render job gains `contents: write` (orphan branch) and
  `pull-requests: write` (comment); the cleanup job only
  `contents: write`. Everything else stays `contents: read`.
- Screenshots render Demo Mode / fixture data only, as today, so nothing
  that identifies a private account is published to the public repo.

## Out of scope
- Before/after diffs against `main`.
- Publishing the brand icons in the comment (artifact only, as today).
- Screenshot comments on fork PRs.
