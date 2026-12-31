// Renders the full programme guide in Live TV: the grid on mobile
// portrait and landscape, Windows and television (with the remote
// focus visible), and the programme detail.
//
// Separate file so the screenshots action can render the same walk
// on the base code for the before side; there the Canales | Guía
// selector does not exist yet, so the walk stops on the channel
// grid and that is the before shot.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

/// Taps a programme block clearly in the future, so the detail
/// opens instead of playback starting.
Future<bool> _openFutureDetail(WidgetTester tester) async {
  final blocks = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('epg-block-');
  });
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  Rect? target;
  var bestLeft = double.infinity;
  for (final element in blocks.evaluate()) {
    // Programmes on air start playing instead of opening the detail.
    final material = element.findAncestorWidgetOfExactType<Material>();
    if (material?.color == AppColors.surfaceHigh) continue;
    final rect = tester.getRect(find.byWidget(element.widget));
    if (rect.left > width * 0.55 && rect.left < bestLeft) {
      bestLeft = rect.left;
      target = rect;
    }
  }
  if (target == null) return false;
  await tester.tapAt(Offset(target.left + 24, target.center.dy));
  await tester.pumpAndSettle();
  return find.byKey(const Key('epg-detail-watch')).evaluate().isNotEmpty;
}

void _guideSuite(
  String platform,
  Size size,
  double dpr, {
  bool detail = true,
  bool remoteFocus = false,
}) {
  testScreenshots('$platform epg guide screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      extraOverrides: [
        televisionProvider.overrideWith((ref) => platform == 'tv'),
      ],
    );
    await enterDemoScreenshot(tester);

    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    if (find.byKey(const Key('live-view-guide')).evaluate().isEmpty) {
      // Base code: no guide yet, the channel grid is the before.
      await shotScreenshot(tester, '$platform-34-epg-guide', dpr);
      if (detail) {
        await shotScreenshot(tester, '$platform-34-epg-guide-detail', dpr);
      }
      return;
    }

    await tester.tap(find.byKey(const Key('live-view-guide')));
    await tester.pumpAndSettle();
    if (remoteFocus) {
      // From the jump buttons down into the grid, then right along
      // the programmes, so the focus ring shows on a block.
      await tester.tap(find.byKey(const Key('epg-jump-now')));
      await tester.pumpAndSettle();
      // A pointer tap does not move the remote focus in tests; put
      // it on the button the way the D-pad walk would.
      final buttonFocus = find.descendant(
        of: find.byKey(const Key('epg-jump-now')),
        matching: find.byType(Focus),
      );
      // The internal focus state has no public type to name here.
      // ignore: avoid_dynamic_calls
      (tester.state(buttonFocus.first) as dynamic).focusNode.requestFocus();
      await tester.pumpAndSettle();
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
    }
    await shotScreenshot(tester, '$platform-34-epg-guide', dpr);

    if (detail && await _openFutureDetail(tester)) {
      await shotScreenshot(tester, '$platform-34-epg-guide-detail', dpr);
      final remind = find.byKey(const Key('epg-detail-reminder'));
      // Base code without reminders: these shots only exist after.
      if (remind.evaluate().isEmpty) return;
      await tester.tap(remind);
      await tester.pumpAndSettle();
      await shotScreenshot(tester, '$platform-35-epg-reminder-set', dpr);
      await tester.tap(find.byKey(const Key('epg-reminders')));
      await tester.pumpAndSettle();
      await shotScreenshot(tester, '$platform-35-epg-reminders', dpr);
    }
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _guideSuite('android', const Size(412, 892), 2.625);
  _guideSuite('android-landscape', const Size(892, 412), 2.625, detail: false);
  _guideSuite('windows', const Size(1280, 800), 1);
  _guideSuite('tv', const Size(960, 540), 2, remoteFocus: true);
}
