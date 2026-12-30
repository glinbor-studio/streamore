// Renders the help of Windows and its entry in the side menu.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  testScreenshots('windows help screenshots', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(tester, const Size(1280, 800), 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'windows-47-help-menu', 1);
    await tester.tap(find.byKey(const Key('help')));
    await tester.pumpAndSettle();
    expect(find.text('Atajos de teclado'), findsOneWidget);
    await shotScreenshot(tester, 'windows-47-help', 1);
    debugDefaultTargetPlatformOverride = null;
  });
}
