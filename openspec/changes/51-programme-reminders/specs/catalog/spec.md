# Catalog

## Requirement: programme reminders

A future programme in the guide SHALL offer adding and removing a
reminder. It SHALL be announced once five minutes before the start and
once at the start, or only at the start when five minutes or less are
left, and open the channel. On
Android it SHALL be announced with the app closed and after a reboot.
Elsewhere it SHALL be announced while the app is open. Signing out
SHALL remove every reminder. Notices SHALL NOT contain URLs or
credentials.

### Scenario: opened from a closed app

- **WHEN** a notification is tapped with the app closed
- **THEN** a plain waiting screen shows until the player comes in,
  never a half loaded home

### Scenario: schedule change

- **WHEN** a refreshed guide moves a reminded programme by up to three
  hours
- **THEN** its reminder moves with it

### Scenario: notification from another account

- **WHEN** a notification of an account that is no longer active is
  tapped
- **THEN** the app opens without playing anything
