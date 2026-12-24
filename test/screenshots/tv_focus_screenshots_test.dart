// Renders the browsing sections at television size with the remote
// focus visible: Movies posters, Live rail and channel card, Series
// posters and a series detail. Separate file so the screenshots
// action can
// render the same walk on the base code for the before side.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  testWidgets('tv live focus screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(tester, const Size(1920, 1080), 1);
    await enterDemoScreenshot(tester);

    // Movies is the first section: right lands on the first poster.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-28-movies-poster-focus', 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-27-live-rail-focus', 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-27-live-card-focus', 1);

    // Series posters and the detail Play focus.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-29-series-poster-focus', 1);
    // Down to a trending poster: Continue watching would play the
    // episode instead of opening the detail.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-30-series-detail-focus', 1);
  });
}
