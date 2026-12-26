# Catalog

## Requirement: programme reminders

A future programme in the guide SHALL offer adding and removing a
reminder. It SHALL be announced about ten minutes before the start, or
at the start when less time is left, once, and open the channel. On
Android it SHALL be announced with the app closed and after a reboot.
Elsewhere it SHALL be announced while the app is open. Signing out
SHALL remove every reminder. Notices SHALL NOT contain URLs or
credentials.

### Scenario: schedule change

- **WHEN** a refreshed guide moves a reminded programme by up to three
  hours
- **THEN** its reminder moves with it

### Scenario: notification from another account

- **WHEN** a notification of an account that is no longer active is
  tapped
- **THEN** the app opens without playing anything
