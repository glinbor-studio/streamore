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
   bound: each publish rewrites `ci/screenshots` as a single orphan
   commit (force-push) that keeps only the folders of the currently open
   PRs and replaces the current PR's folder. There is no cleanup job on
   close: a closed PR's folder is pruned on the next publish from any
   PR, which keeps the branch bounded to the PRs in flight.

## Safety
- Runs on `pull_request`, never `pull_request_target`. The publish step
  additionally requires the head branch to live in this repository
  (`github.event.pull_request.head.repo.full_name == github.repository`),
  so fork PRs — whose token is read-only — skip publishing silently
  instead of failing, while the render itself still runs.
- The render job gains `contents: write` (shared screenshots branch) and
  `pull-requests: write` (comment). Everything else stays
  `contents: read`.
- Screenshots render Demo Mode / fixture data only, as today, so nothing
  that identifies a private account is published to the public repo.

## Out of scope
- Before/after diffs against `main`.
- Screenshot comments on fork PRs.
- Keeping run artifacts: the PR comment replaces them.
