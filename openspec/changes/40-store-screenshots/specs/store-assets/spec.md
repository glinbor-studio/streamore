# Store assets

## Requirement: reproducible Store screenshots and trailer
The Microsoft Store screenshots and trailer SHALL live in
`docs/screenshots/store/` and be regenerable from the current code
with `tool/generate_store_assets.sh`, rendering the real UI at
1920x1080 with a fully fictitious catalog fed through the data
layer. No real provider data, brands or people SHALL appear.

### Scenario: regenerating before a Store submission
- **WHEN** the script runs on a release commit
- **THEN** the six screenshots and the trailer are rebuilt from
  that code, ready to review and upload to Partner Center

### Scenario: normal CI
- **WHEN** CI runs analyze, tests or the PR screenshot render
  without `STORE_SCREENSHOTS_DIR`
- **THEN** the Store suite is skipped and nothing changes

## Requirement: platform differentiators without fake UI
The listing copy and trailer SHALL highlight Windows and Android
and the Android PiP window. Windows screenshots SHALL only show
real Windows UI.

### Scenario: PiP in the listing
- **WHEN** the Store listing is updated from the README copy
- **THEN** PiP appears in features and trailer cards, not painted
  over a Windows screenshot
