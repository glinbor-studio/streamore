# Auth

## Requirement: editing the account

The app SHALL offer an "Editar cuenta" entry in the account menu on
phones and in the rail on wide windows, except in Demo Mode. It SHALL
change the details of the stored Xtream account or M3U playlist
without deleting any local data.

### Scenario: the provider moves to another address

- **WHEN** a new server is saved and the provider accepts it
- **THEN** progress, watched marks, library, favorites, downloads,
  hidden categories and reminders are kept

### Scenario: the provider rejects the new details

- **WHEN** the new details are not accepted
- **THEN** the form explains why and the stored account is unchanged
