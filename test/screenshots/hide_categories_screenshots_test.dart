// Renders Live with Música and Documentales hidden: the note next
// to the picker, the open category picker with its «Elegir qué
// categorías se ven» footer, and that panel with their switches off,
// over the real app and demo data.
//
// Separate file on purpose: the screenshots action copies the PR
// tests onto the base to render the "before" side, and the hidden
// categories repository does not exist there yet, so this file
// fails to load on the base and its screens publish as new while
// the rest still render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

void _hideCategoriesSuite(String platform, Size size, double dpr) {
  testScreenshots('$platform hide categories screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      extraOverrides: [
        hiddenLiveCategoriesRepositoryProvider.overrideWithValue(
          PrefsHiddenLiveCategoriesRepository(
            reader: () => Future.syncValue('{"demo":[5,6]}'),
            writer: (_) => Future.value(),
          ),
        ),
      ],
    );
    await enterDemoScreenshot(tester);

    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-18-live-hidden-note', dpr);

    await tester.tap(find.byKey(const Key('category-picker')).hitTestable());
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-18-live-category-sheet', dpr);
    await tester.ensureVisible(find.byKey(const Key('category-hide')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-hide')));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-18-live-hide-categories', dpr);
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _hideCategoriesSuite('windows', const Size(1280, 800), 1);
  _hideCategoriesSuite('android', const Size(412, 892), 2.625);
}
