# Tasks

1. [x] Render base and PR in the same job (base in a git worktree),
   compare PNGs by SHA-256 and publish only the changed screens as
   before/after pairs, keeping the single-commit cleanup of
   `ci/screenshots` and the fork guard from change 21
2. [x] Comment becomes a before/after table of changed screens only,
   or «Sin cambios visuales» when none differ, updated in place via the
   existing marker
3. [ ] Paste the final workflow YAML from the PR description into
   `.github/workflows/screenshots.yml` on this branch (the Muse
   GitHub App has no `workflows` permission, so this step is manual)
4. [ ] Open a PR touching one screen and confirm the comment shows only
   that screen before/after; push a no-visual-change commit and
   confirm it switches to «Sin cambios visuales»
