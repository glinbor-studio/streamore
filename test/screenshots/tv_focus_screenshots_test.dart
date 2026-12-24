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
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/widgets/action_sheet.dart';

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

  testWidgets('tv login, library and player options focus', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(tester, const Size(1920, 1080), 1);

    // Login opens with the source selector focused; OK picks M3U.
    await shotScreenshot(tester, 'tv-31-login-focus', 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-31-login-m3u-focus', 1);

    // Mi lista: rail down to it, right onto the first folder, menu
    // key opens its options with the first action focused.
    await enterDemoScreenshot(tester);
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-32-library-folder-focus', 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-32-library-menu-focus', 1);
  });

  testWidgets('tv player options focus', (tester) async {
    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      fakeVideo(
        Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showActionSheet(
                context,
                title: 'Canal demo',
                actions: [
                  SheetAction(
                    icon: Icons.live_tv,
                    key: const Key('player-option-channels'),
                    label: 'Canales',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.calendar_view_day_outlined,
                    key: const Key('player-option-guide'),
                    label: 'Guía',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.graphic_eq,
                    key: const Key('player-option-audio'),
                    label: 'Audio',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.subtitles_outlined,
                    key: const Key('player-option-subtitles'),
                    label: 'Subtítulos',
                    onTap: () {},
                  ),
                  SheetAction(
                    icon: Icons.fit_screen_outlined,
                    key: const Key('player-option-fit'),
                    label: 'Ajustar imagen',
                    onTap: () {},
                  ),
                ],
              ),
              child: const Text('Opciones'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Opciones'));
    await tester.pumpAndSettle();
    // Down and back up: keyboard highlight, first option focused.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'tv-33-player-options-focus', 1);
  });
}
