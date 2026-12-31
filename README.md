<p align="center"><img src="docs/brand/logo.png" alt="Streamore" width="120"></p>

<h1 align="center">Streamore</h1>

A free player for your own IPTV subscription on **Android**, **Android TV / Fire TV** and **Windows**. It works with any Xtream-compatible provider or M3U playlist URL (live TV, movies and series) and has a Netflix-style interface. Built with Flutter.

> No content is bundled. Try it right away with **Demo Mode** (fictional catalog; streams are open Blender Foundation films), or sign in with your own Xtream account or M3U playlist.

## Features
- **Live TV, movies and series** from your own Xtream-compatible provider or M3U playlist, with search, detail pages, channel zapping and a picker to choose which categories are shown.
- **M3U playlists:** sign in with an M3U/M3U8 URL and an optional XMLTV guide URL. Movies and series are recognised from strong playlist signals; anything that cannot be classified confidently stays visible in Live TV, and live-only playlists say so in the Movies and Series tabs.
- **Programme guide** for every channel, hour by hour, on channel cards and in the player, with reminders you can set from either guide.
- **Made for the TV remote:** browse with the arrows, and the account can be typed on the phone by scanning a QR code instead of using the on-screen keyboard.
- **Continue watching** and a **My list** with your own folders (rename, reorder, delete).
- **Downloads** to watch movies and episodes offline.
- **Sync:** pass your progress, lists and favourites between the phone and a TV or PC by scanning a QR code. It goes straight from one device to the other, on your own network.
- **Backup:** export your progress, lists and favourites to a file and restore them on another device. It never contains your server or password.
- **Audio and subtitle picker** that names tracks by language, and a player that recovers from dropped streams without leaving the screen, automatically trying another copy of the same channel when one fails and remembering the copy that worked.
- **Spoiler-aware episodes:** the synopsis and still of unwatched episodes stay hidden until you reveal them.
- **Phone, desktop and TV** layouts: bottom navigation on phones, labelled navigation rail and wider grids on desktop and TV, plus picture-in-picture on Android.
- **At home on Windows:** the window opens where you left it, only one runs at a time, and media keys and keyboard shortcuts work. Help lists them, and the gestures and remote buttons of the other devices.
- **Accessible:** visible keyboard focus ring and text contrast covered by tests (WCAG AA).
- **Private by default:** no telemetry or analytics, credentials stay on the device.

## Screenshots
Rendered from the real app UI with a fully fictional catalog, using the same captures as the Microsoft Store listing in [`docs/screenshots/store`](docs/screenshots/store/README.md). The interface is in Spanish.

| Live TV with EPG | Movies and trending |
|---|---|
| ![Live TV with the current programme on every channel](docs/screenshots/store/01-directo-epg.png) | ![Movies with trending titles and recent additions](docs/screenshots/store/03-peliculas-tendencias.png) |
| **Movie detail** | **Series** |
| ![Movie detail page with synopsis and actions](docs/screenshots/store/04-ficha-pelicula.png) | ![Series with trending titles and recent additions](docs/screenshots/store/05-series.png) |
| **Player and channel list** | **My list** |
| ![Player with the channel list open for zapping](docs/screenshots/store/02-reproductor-lista-canales.png) | ![My list with custom folders](docs/screenshots/store/06-mi-lista.png) |

> Demo Mode streams open Blender Foundation films (CC BY) as placeholders for every title.

## Download
Streamore is available on the [Microsoft Store](https://apps.microsoft.com/detail/9NHR5R59ZSVC) for Windows. Installable builds are also published in [GitHub Releases](../../releases):
- `streamore-android.apk` (Android phones, Android TV and Fire TV). On a TV, install it with the Downloader app and the code `4392890`.
- `streamore-windows-setup.exe` (Windows installer)

## Architecture
`lib/features/<feature>/{domain,data,presentation}` plus `lib/shared`.
Layer rules are enforced by `test/architecture/layers_test.dart` and CI.

## Privacy
No telemetry or analytics. Xtream credentials and playlist URLs stay on your device. See [Privacy Policy](docs/PRIVACY.md).

## Development
```
flutter pub get
flutter analyze --fatal-infos
flutter test
```
Changes are specified first with OpenSpec in `openspec/changes/`.

### Windows QA
Smart App Control blocks unsigned local Windows builds. See [docs/WINDOWS_QA.md](docs/WINDOWS_QA.md) for the disposable-VM loop and the signed Store pre-production QA.

### Microsoft Store package (MSIX)
```
flutter build windows --release
powershell -ExecutionPolicy Bypass -File msix/pack.ps1 -Version 1.0.0.0
```
The resulting unsigned `.msix` is in `build/msix/output/`; Microsoft re-signs it after Store certification. Submission notes are in [docs/CERTIFICATION_NOTES.md](docs/CERTIFICATION_NOTES.md).

## Credits
Playback uses [media_kit](https://github.com/media-kit/media-kit) with the bundled [libmpv](https://mpv.io) (LGPL-2.1+), linked dynamically. Open demo videos by the [Blender Foundation](https://www.blender.org/about/projects/) (CC BY).

## License
Proprietary, all rights reserved. The source is visible but may not be used, copied, modified, distributed or monetized without written permission. See [LICENSE](LICENSE).
