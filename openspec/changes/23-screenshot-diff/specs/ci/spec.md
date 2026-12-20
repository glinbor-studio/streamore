# CI

## Requirement: screenshot comment shows only changed screens
When the Screenshots workflow runs for a pull request whose head branch
lives in this repository, it SHALL render the screens and icons of both
the PR base and the PR head in the same job, compare the PNGs by hash,
and keep exactly one comment on the pull request (identified by the
`<!-- screenshots-comment -->` marker, updated in place on each push)
showing only the screens that differ, as before/after pairs published
under `pr-<number>/before/` and `pr-<number>/after/` on the shared
orphan branch `ci/screenshots`. Screens present on only one side SHALL
be shown with an empty counterpart. When no screen differs, the comment
SHALL say «Sin cambios visuales» and carry no images. It SHALL NOT
upload run artifacts.

### Scenario: one screen changes
- **WHEN** a PR changes a single rendered screen
- **THEN** the comment shows only that screen, before and after, naming
  the base and head commits, and no unchanged screen is published

### Scenario: no visual change
- **WHEN** every rendered PNG is identical between base and PR
- **THEN** the comment says «Sin cambios visuales» with no images

### Scenario: new or removed screen
- **WHEN** a screen exists only in the PR or only in the base
- **THEN** it appears in the table with the missing side marked as new
  or removed, and the job does not fail

### Scenario: fork pull request
- **WHEN** the PR head lives in a fork
- **THEN** the screens still render, no branch is pushed, no comment is
  posted and the job does not fail

## Requirement: shared screenshots branch stays bounded
Every publish SHALL rewrite `ci/screenshots` as a single orphan commit
(force-push), keeping only the folders of the currently open pull
requests, so the branch history never grows and folders of closed pull
requests are pruned on the next publish.

### Scenario: publish alongside other PRs
- **WHEN** a PR publishes while other PRs already have folders on
  `ci/screenshots`
- **THEN** the other open PRs' folders survive, the current folder is
  replaced and the branch still has exactly one commit
