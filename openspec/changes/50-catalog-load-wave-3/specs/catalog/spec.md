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
