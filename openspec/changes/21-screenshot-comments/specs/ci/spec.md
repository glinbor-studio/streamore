# CI

## Requirement: screenshots visible on the pull request
When the Screenshots workflow renders screens for a pull request whose head
branch lives in this repository, it SHALL publish the PNGs to the shared
orphan branch `ci/screenshots` under `pr-<number>/` and SHALL keep exactly
one comment on the pull request showing every screen and icon inline,
updated in place on each push and identified by the
`<!-- screenshots-comment -->` marker. It SHALL NOT upload run artifacts.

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

### Scenario: PR merged or closed
- **WHEN** a PR is closed and another PR later publishes
- **THEN** the closed PR's `pr-<number>/` folder is pruned by that
  publish and the branch still has exactly one commit
