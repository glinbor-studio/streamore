// Renders the keyboard shortcuts help over the real app.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_shortcuts_test.dart' show pressQuestion;
import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  testScreenshots('windows shortcuts screenshot', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(tester, const Size(1280, 800), 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await pressQuestion(tester);
    await tester.pumpAndSettle();
    expect(find.text('Atajos de teclado'), findsOneWidget);
    await shotScreenshot(tester, 'windows-47-shortcuts', 1);
    debugDefaultTargetPlatformOverride = null;
  });
}
