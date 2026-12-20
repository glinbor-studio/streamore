# Tasks

1. [x] Publish rendered screens and icons to the shared orphan
   `ci/screenshots` branch (`pr-<number>/` folder) and upsert one
   inline-images comment on the PR
2. [x] Clean the shared branch on every use: rewrite it as a single
   orphan commit keeping other open PRs' folders, and remove the
   folder when its PR closes (deleting the branch when it empties)
3. [ ] Paste the final workflow YAML from the PR description into
   `.github/workflows/screenshots.yml` on this branch (the Muse
   GitHub App has no `workflows` permission, so this step is manual)
4. [ ] Open a PR touching `lib/**` and confirm the comment appears, then
   push again and confirm the same comment updates instead of duplicating
5. [ ] Close a PR with screenshots and confirm its folder is removed and
   `ci/screenshots` stays a single commit
