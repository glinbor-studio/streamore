<p align="center"><img src="docs/brand/logo.png" alt="Streamore" width="120"></p>

<h1 align="center">Streamore</h1>

A free player for your own IPTV subscription on **Android** and **Windows**. It works with any Xtream-compatible provider or M3U playlist URL (live TV, movies and series) and has a Netflix-style interface. Built with Flutter.

> No content is bundled. Try it right away with **Demo Mode** (fictional catalog; streams are open Blender Foundation films), or sign in with your own Xtream account or M3U playlist.

## Features
- **Live TV, movies and series** from your own Xtream-compatible provider or M3U playlist, with category filters, search, EPG and detail pages.
- **Continue watching** and a **My list** with your own folders (rename, reorder, delete).
- **Audio and subtitle picker** that names tracks by language, and a player that recovers from dropped streams without leaving the screen.
- **Spoiler-aware episodes:** the synopsis and still of unwatched episodes stay hidden until you reveal them.
- **Android and Windows** layouts: bottom navigation on phones, labelled navigation rail and wider grids on desktop.
- **Accessible:** visible keyboard focus ring and text contrast covered by tests (WCAG AA).
- **Private by default:** no telemetry or analytics, credentials stay on the device.

## Screenshots
Rendered from the real app code with the bundled **Demo Mode** catalog (fictional titles, generated artwork). They are produced in CI by [`test/screenshots`](test/screenshots/screenshots_test.dart), so they always match the current UI. Layouts shown: Windows (1280x800, labelled navigation rail) and Android phone (412x892, bottom navigation). The interface is in Spanish.

### Windows
| Movies | Movie detail |
|---|---|
| ![Movies](docs/screenshots/windows-2-movies.png) | ![Movie detail](docs/screenshots/windows-3-movie-detail.png) |
| **Series** | **Live TV** |
| ![Series](docs/screenshots/windows-5-series.png) | ![Live TV](docs/screenshots/windows-6-live.png) |

**My list** (own folders, remove button inside each poster):

![My list](docs/screenshots/windows-13-library.png)

### Android
| Login | Movies | Movie detail | Series | Live TV |
|---|---|---|---|---|
| ![Login](docs/screenshots/android-1-login.png) | ![Movies](docs/screenshots/android-2-movies.png) | ![Movie detail](docs/screenshots/android-3-movie-detail.png) | ![Series](docs/screenshots/android-5-series.png) | ![Live TV](docs/screenshots/android-6-live.png) |

> Demo Mode streams open Blender Foundation films (CC BY) as placeholders for every title.

## Download
Installable builds are published in [GitHub Releases](../../releases):
- `streamore-android-arm64-vX.Y.Z.apk` (most phones) and `streamore-android-armv7-vX.Y.Z.apk` (older 32-bit phones)
- `streamore-windows-vX.Y.Z-setup.exe` (installer) and `...-portable.zip`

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
