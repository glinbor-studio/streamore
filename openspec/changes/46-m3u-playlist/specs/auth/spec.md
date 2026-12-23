# Auth

## Requirement: M3U playlist sign-in

The sign-in screen SHALL offer an Xtream / Lista M3U selector in the
existing selector style. M3U sign-in SHALL take a playlist URL and an
optional EPG URL, SHALL download and parse the playlist before
creating a session, and SHALL accept `http` as well as `https`.
Errors SHALL be shown in Spanish and SHALL NOT contain the URL or its
parameters. The Xtream and Demo flows SHALL NOT change.

### Scenario: invalid playlist

- **WHEN** the URL is invalid, unreachable, not a playlist or empty
- **THEN** no session is created and a Spanish error explains why,
  without showing the URL

## Requirement: M3U session persistence

The playlist URL and optional EPG URL SHALL be stored in secure
storage, never in plain preferences. Reopening the app SHALL restore
the M3U session without asking for the URL again. A temporary
network failure while restoring or refreshing SHALL NOT delete the
stored session; the user SHALL be offered retry, change of source or
sign-out. Signing out SHALL delete the stored URLs and account data
as with Xtream. Previously stored Xtream credentials SHALL keep
working unchanged.

### Scenario: provider down on reopen

- **WHEN** the app reopens and the playlist cannot be downloaded
- **THEN** the stored session survives and retry is offered instead
  of asking for the URL again
