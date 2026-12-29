# Backup

## Requirement: exporting the local data

The app SHALL offer a "Copia de seguridad" entry in the account menu on
phones and in the rail on wide windows, except in Demo Mode. Exporting
SHALL save progress, watched marks, library, channel preferences,
hidden categories and video fit in one file chosen by the user. The file
SHALL NOT contain the server, the user name, the password or a playlist
URL.

### Scenario: moving to another device

- **WHEN** a copy is exported and restored on another device with the
  same account
- **THEN** that data is recovered there

## Requirement: restoring a copy

The app SHALL check the whole file and show its date and contents before
changing anything, and SHALL let the user combine it with the current
data or replace it.

### Scenario: combining

- **WHEN** a copy is combined
- **THEN** the latest progress of each title is kept, everything else is
  joined, and combining it again changes nothing

### Scenario: the file cannot be used

- **WHEN** the file is damaged, too large, from a later version or from
  another account
- **THEN** the screen explains why and no data changes

### Scenario: a write fails halfway

- **WHEN** one value cannot be stored
- **THEN** every value goes back to what it was
