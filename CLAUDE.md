# Streamore

Generic OTT player (Flutter, `media_kit`) with a Netflix-style UI for Android and Windows. It bundles no content; it plays the catalog of the user's own Xtream-compatible provider, plus a **Demo Mode** with open Blender Foundation films.

## Commands
```
flutter pub get                 # on Windows needs Developer Mode on (symlinks)
flutter analyze --fatal-infos   # must be clean
flutter test                    # all tests must pass
```
Android emulator run (the flag works around black video on emulators):
```
flutter run -d emulator-5554 --dart-define=STREAMORA_ANDROID_EMULATOR=true
```
Windows QA: see `docs/WINDOWS_QA.md`. Smart App Control blocks unsigned local builds; do not turn it off on the host.

## Layout
- `lib/features/<feature>/{domain,data,presentation}` for `auth`, `catalog`, `library`, `player`.
- `lib/app` wires features together (shell, "Continue watching", My list, session cleanup).
- `lib/shared` holds the theme (`theme/app_theme.dart`, `AppColors`) and reusable widgets.
- `test/` mirrors `lib/`. `test/architecture/layers_test.dart` enforces layer isolation by inspecting imports; a new import that breaks a layer fails it.
- Behaviour changes start as an OpenSpec change in `openspec/changes/<NN-name>/`.

## Conventions
- Languages: everything the user sees is in Spanish (app text, issues and release notes); everything technical is in English (code, comments, commit messages and pull requests). The Microsoft Store listing is in Spanish and English.
- Lints come from `very_good_analysis`; keep `flutter analyze --fatal-infos` at zero issues.
- Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- Constructors use the new-style `const new(...)` form; keep that style.
- Format only the files you touched. Running `dart format` over the whole tree reformats unrelated files.
- Write the failing test first, then the fix. One commit per fix, conventional commit messages (`fix(player): ...`).
- Work on a branch (`feat/`, `fix/`, `chore/`, `docs/`, `ci/`, `perf/`), never on `main`. PRs are squash-merged and must pass CI: `verify`, `render`, `build-android`, `build-windows`.

## Things to know
- Notices with an action (a SnackBar with "Deshacer") stay on screen forever in this Flutter version unless told otherwise. Use `showUndoSnackBar` in `lib/shared/widgets/undo_snackbar.dart`.
- Signing out wipes credentials, progress, watched marks, My list, programme reminders, the saved Xtream catalog and the artwork cache on purpose (`lib/app/session_cleanup.dart`).
- The search field follows the query state, so clearing the query from outside empties the box.
- `media_kit_video` 2.0.1 does not rebuild its controls when the theme changes, so player labels go through a `ValueNotifier`. Do not copy or patch third-party code.
- Mobile gestures (volume, brightness) only work while the controls are hidden. Windows uses the desktop controls instead.

## Never commit
- Real server URLs, usernames, passwords, license files or keystores. Use fixtures and Demo Mode data only.
- Anything that identifies a private account or service. This repository is public.

## Releases
Pushing a `v*` tag runs the Release workflow: three public downloads (`streamore-android-<tag>.apk`, `streamore-android-legacy-<tag>.apk`, `streamore-windows-<tag>-setup.exe`) plus an unsigned MSIX as the `msix-store` artifact. Release notes are user-facing Spanish: write them in `docs/releases/<tag>.md` before tagging (template in `docs/releases/TEMPLATE.md`); without that file GitHub generates them from PR titles, excluding ci/docs/chore. Test APK prereleases (`pr-<number>`) are deleted automatically when their PR closes. Store submission steps are in `docs/MICROSOFT_STORE_SUBMISSION.md`.
