# CI

## Requirement: screenshots visible on the pull request
When the Screenshots workflow renders screens for a pull request whose head
branch lives in this repository, it SHALL publish the PNGs to an orphan
branch `screenshots/pr-<number>` (one force-pushed commit) and SHALL keep
exactly one comment on the pull request showing every screen inline,
updated in place on each push and identified by the
`<!-- streamore-screenshots -->` marker.

### Scenario: first push
- **WHEN** a PR touching `lib/**` is opened
- **THEN** a comment appears with each rendered screen inline, naming the
  head commit it was rendered from

### Scenario: later pushes
- **WHEN** new commits are pushed to the same PR
- **THEN** the existing comment is edited to the new render and no second
  screenshot comment is created

### Scenario: fork pull request
- **WHEN** the PR head lives in a fork
- **THEN** no branch is pushed and no comment is posted; the artifacts are
  still uploaded

## Requirement: screenshots branch cleanup
When a pull request with a screenshots branch is closed, the workflow
SHALL delete `screenshots/pr-<number>`.

### Scenario: PR merged or closed
- **WHEN** the PR is closed
- **THEN** its screenshots branch no longer exists
