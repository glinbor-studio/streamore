# Updates

## Requirement: update notice on entry

On entry, a build from the GitHub channel SHALL check the latest
stable GitHub release at most once a day and, when it is newer
than the installed version, SHALL show a dialog with the new
version, the release notes and Update / Later / No actions. The
dialog SHALL NOT cover sign-in or interrupt playback. Offline or
on error the app SHALL start silently with no update error.

### Scenario: newer release exists

- **WHEN** the app is opened with an older version installed
- **THEN** the notice shows the new version and what it includes

### Scenario: later and no

- **WHEN** Later is picked
- **THEN** the notice closes and shows again on the next app
  opening, not when switching sections
- **WHEN** No is picked
- **THEN** that version never prompts again and only a still
  newer release prompts

## Requirement: fixed updates place

The app SHALL offer a fixed "Actualizaciones" entry in the
account menu on phones and in the rail beside sign-out on wide
windows, with a pending dot when an update is available, even
after No. It SHALL show the installed version, the latest
available one, its notes and an Update or Check now action.

## Requirement: installing the update

Update SHALL download the asset that matches the device (arm64
or legacy APK on Android phones, the setup on Windows, with
progress) and open the system installer for the user to confirm.
On Android TV / Fire TV the notice SHALL show the Downloader
code 4392890 instead of downloading directly.

## Requirement: channels that never prompt

Builds from the Microsoft Store channel and pull request test
builds SHALL never check or prompt. The check SHALL send no user
or account data, only request the public latest release.
