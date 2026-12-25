# Catalog

## Requirement: one playlist download per sign-in

Signing in with an M3U playlist SHALL download it once: the first
catalog load SHALL reuse the playlist downloaded to validate the
sign-in. Retries and later sessions SHALL download it again.

### Scenario: signing in with a playlist

- **WHEN** a playlist is validated at sign-in and the catalog loads
- **THEN** the playlist is downloaded once

## Requirement: channel guides reuse the playlist guide

With an M3U playlist, asking for the guide of one channel SHALL read
the last non-empty guide downloaded in the session. The scheduled
refresh SHALL still download the guide.

### Scenario: channel without a running programme

- **WHEN** the guide is loaded and a channel has no programme in it
- **THEN** its guide is empty and nothing is downloaded

## Requirement: saved Xtream catalog

Xtream catalog lists SHALL be saved on the device per account. A later
launch SHALL show the saved lists at once and download them again
behind; a changed list SHALL replace the shown one without a loading
state. A failed or empty download SHALL keep the saved list. Signing
out SHALL delete the saved lists. Playback URLs and credentials SHALL
NOT be saved, and M3U catalogs SHALL NOT be saved.

### Scenario: opening offline

- **WHEN** the app opens without network and a saved catalog exists
- **THEN** the saved lists are shown

### Scenario: signing out during a download

- **WHEN** the user signs out while a list is downloading
- **THEN** the saved lists are deleted and the download saves nothing
