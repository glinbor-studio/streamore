# Tasks

1. [x] Publish rendered screens and icons to the shared orphan
   `ci/screenshots` branch (`pr-<number>/` folder) and upsert one
   inline-images comment on the PR
2. [x] Clean the shared branch on every use: rewrite it as a single
   orphan commit keeping only the folders of currently open PRs, so
   folders of closed PRs are pruned on the next publish
3. [x] Guard the publish step against forks: it only runs when the head
   branch lives in this repository, so fork PRs render but skip
   publishing silently instead of failing on the read-only token
4. [ ] Paste the final workflow YAML from the PR description into
   `.github/workflows/screenshots.yml` on this branch (the Muse
   GitHub App has no `workflows` permission, so this step is manual)
5. [ ] Open a PR touching `lib/**` and confirm the comment appears, then
   push again and confirm the same comment updates instead of duplicating
6. [ ] Close a PR with screenshots, publish from another PR and confirm
   the closed PR's folder is pruned and `ci/screenshots` stays a single
   commit
