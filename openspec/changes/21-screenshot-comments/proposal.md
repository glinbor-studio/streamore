# 21 · Screenshots in the pull request comment

## Why
The Screenshots workflow renders the UI on every PR that touches `lib/**`,
but the PNGs only landed in the `screenshots` artifact of the run.
Reviewing a visual change meant opening Checks, finding the run,
downloading a zip and opening the images locally, so in practice nobody
looked at them.

## What changes
1. After rendering, the workflow publishes the PNGs to one shared orphan
   branch, `ci/screenshots`, in a `pr-<number>/` folder per pull request
   (`screens/` and `brand/` inside). No binaries ever land on the PR
   branch or on `main`, and the `screenshots`/`brand` artifacts are no
   longer uploaded: the comment is the only output.
2. It posts one comment on the PR with every screen and icon inline in a
   table, and updates that same comment in place on every push (found by
   the `<!-- screenshots-comment -->` marker), so the PR never
   accumulates screenshot comments.
3. The shared branch is cleaned on every use so it never grows without
   bound: each publish and each cleanup rewrites `ci/screenshots` as a
   single orphan commit (force-push) that keeps the folders of the other
   open PRs and replaces (or, on close, removes) the current PR's
   folder. When the last folder is removed, the branch is deleted.
4. Closing a PR triggers a cleanup job that removes its `pr-<number>/`
   folder with the same single-commit rewrite.

## Safety
- Runs on `pull_request`, never `pull_request_target`: fork PRs get a
  read-only token, and the publish/cleanup steps additionally require the
  head branch to live in this repository, so fork PRs publish nothing
  and do not fail.
- The render job gains `contents: write` (shared screenshots branch) and
  `pull-requests: write` (comment); the cleanup job only
  `contents: write`. Everything else stays `contents: read`.
- A single concurrency group serializes every publish/cleanup of the
  shared branch, so two PRs rendering at once cannot overwrite each
  other's folders.
- Screenshots render Demo Mode / fixture data only, as today, so nothing
  that identifies a private account is published to the public repo.

## Out of scope
- Before/after diffs against `main`.
- Screenshot comments on fork PRs.
- Keeping run artifacts: the PR comment replaces them.
