// Renders Live at television size with the remote focus visible:
// first on the rail section, then on a channel card after moving
// right with the D-pad. Separate file so the screenshots action can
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
  });
}
