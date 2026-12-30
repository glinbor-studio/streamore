// Renders the sign-in of a television with its entry to use the phone, and
// the screen with the code.
//
// Separate file on purpose: the screen does not exist on the base, so its
// screens publish as new while the rest still render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';

import '../features/auth/phone_sign_in_fakes.dart';
import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  testScreenshots('tv phone sign-in screenshots', (tester) async {
    // The size a 1080p television reports.
    const size = Size(960, 540);
    const dpr = 2.0;
    final phone = FakePhoneSignIn();
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      extraOverrides: [
        televisionProvider.overrideWith((ref) => true),
        phoneSignInStarterProvider.overrideWithValue(phone.start),
      ],
    );
    await shotScreenshot(tester, 'tv-47-phone-sign-in-entry', dpr);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-47-phone-sign-in', dpr);
    phone.expire();
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-47-phone-sign-in-expired', dpr);
  });
}
