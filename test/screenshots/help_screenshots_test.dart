// Renders the help of each device and its entry in the menu.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void _suite(
  String platform,
  Size size,
  double dpr, {
  TargetPlatform target = TargetPlatform.android,
  bool television = false,
}) {
  testScreenshots('$platform help screenshots', (tester) async {
    debugDefaultTargetPlatformOverride = target;
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      extraOverrides: [televisionProvider.overrideWith((ref) => television)],
    );
    await tester.pumpAndSettle();
    final demo = find.byKey(const Key('demo'));
    await tester.ensureVisible(demo);
    await tester.pumpAndSettle();
    await tester.tap(demo);
    await tester.pumpAndSettle();
    final menu = find.byKey(const Key('profile-menu'));
    if (menu.evaluate().isNotEmpty) await tester.tap(menu);
    await shotScreenshot(tester, '$platform-47-help-menu', dpr);
    await tester.tap(find.byKey(const Key('help')));
    await shotScreenshot(tester, '$platform-47-help', dpr);
    debugDefaultTargetPlatformOverride = null;
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _suite('windows', const Size(1280, 800), 1, target: TargetPlatform.windows);
  _suite('android', const Size(412, 892), 2.625);
  _suite('tv', const Size(960, 540), 2, television: true);
}
