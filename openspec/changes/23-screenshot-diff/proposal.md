# 23 · Screenshot comment shows only what changed

## Why
Since change 21 the Screenshots workflow posts every rendered screen and
icon in one PR comment: around forty PNGs (login, movies, series, live,
player, library, on mobile and Windows, plus brand icons). Most of them
are identical to `main` on any given PR, so the one screen the change
actually touched drowns in noise and reviewing the comment is a chore.

## What changes
1. The render job renders twice in the same run: the PR head as today,
   and the PR base (`pull_request.base.sha`) in a separate git worktree,
   with the same Flutter version and runner, so the two sets are
   comparable.
2. It compares the PNGs by SHA-256 hash. Only screens whose file differs
   between base and PR — or that exist on only one side — are published,
   as before/after pairs under `pr-<number>/before/` and
   `pr-<number>/after/` on the shared orphan `ci/screenshots` branch.
   A screen only in the PR reads "— (nueva)" on the before side; one
   only in the base reads "— (eliminada)" on the after side.
3. The single updatable comment (same `<!-- screenshots-comment -->`
   marker) becomes a before/after table with just the changed screens,
   naming the base and head commits. When nothing differs it says
   «Sin cambios visuales» and carries no images.
4. Everything from change 21 stays: single orphan commit rewritten on
   every publish keeping only open PRs' folders, no run artifacts, and
   the fork guard (`head.repo.full_name == github.repository`) so fork
   PRs render but skip publishing silently. `workflow_dispatch` still
   just renders the current ref and publishes nothing.

## Safety
- Same permissions as today: `contents: write` and
  `pull-requests: write` on the render job only, `contents: read`
  elsewhere; `pull_request`, never `pull_request_target`.
- The base render uses the base commit's own screenshot tests and Demo
  Mode / fixture data only, as today, so nothing private is published.
- If the base render fails (for example the PR adds a screen test the
  base does not have), the job continues with whatever rendered and the
  missing side counts as new instead of failing the PR.

## Out of scope
- Pixel-diff overlays or percentage-changed scores: exact-hash pairs are
  enough to spot the change.
- Screenshot comments on fork PRs.
