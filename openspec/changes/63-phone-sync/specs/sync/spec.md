# Sync

## Requirement: syncing the phone with another device

A television or a Windows computer SHALL show a one-time code that opens
the app in the phone. The phone SHALL show what both devices hold before
anything changes, and SHALL let the user leave both with the same data or
pass it one way.

### Scenario: both devices

- **WHEN** the user syncs both
- **THEN** the latest progress of each title is kept, everything else is
  joined, both devices hold the same and syncing again changes nothing

### Scenario: one way

- **WHEN** the user passes the data one way
- **THEN** the device that receives it ends like the other, after a
  warning about what is deleted

### Scenario: something fails

- **WHEN** a device cannot store the data or the connection is lost
- **THEN** no device is left with part of it, and the phone says which one
  has finished, or that it is not known

## Requirement: only the right phone gets the data

The data SHALL travel encrypted between the two devices, without the
server, the user name, the password or a playlist URL. The code SHALL work
once and expire in 10 minutes.

### Scenario: another code or account

- **WHEN** a phone has another code, or uses another account
- **THEN** it receives nothing and changes nothing
