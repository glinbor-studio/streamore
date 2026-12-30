// Renders the edit account form and the entries that open it, over the
// real app and demo data with a fictional account.
//
// Separate file on purpose: the form does not exist on the base, so its
// screens publish as new while the rest still render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credentials.dart';

import '../features/auth/fakes.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void _suite(String platform, Size size, double dpr) {
  testScreenshots('$platform edit account screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      authRepository: XtreamAuthRepository(
        store: FakeCredentialStore()
          ..stored = const Credentials(
            server: 'http://example.com:8080',
            username: 'usuario',
            password: 'password',
          ),
        checker: (_) async {},
      ),
    );
    await tester.pumpAndSettle();

    final menu = find.byKey(const Key('profile-menu'));
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
    } else {
      // The menu of the phone is in the update screenshots.
      await shotScreenshot(tester, '$platform-45-edit-account-entry', dpr);
    }
    await tester.tap(find.byKey(const Key('edit-account')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-45-edit-account', dpr);
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _suite('android', const Size(412, 892), 2.625);
  _suite('windows', const Size(1280, 800), 1);
  _suite('tv', const Size(1920, 1080), 1);
}
