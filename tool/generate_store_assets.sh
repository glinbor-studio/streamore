#!/usr/bin/env bash
# Regenerate the Microsoft Store screenshots and trailer from the
# current code: real UI at 1920x1080, fully fictitious catalog
# (test/screenshots/store_screenshots_test.dart + store_art).
# Output: docs/screenshots/store/. See its README.md.
set -euo pipefail
cd "$(dirname "$0")/.."

export STORE_SCREENSHOTS_DIR="$PWD/docs/screenshots/store"
flutter test test/screenshots/store_screenshots_test.dart
python3 tool/generate_store_trailer.py docs/screenshots/store
echo "Store assets regenerated in docs/screenshots/store/"
