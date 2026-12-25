import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

Border? _ringBorder(WidgetTester tester, Finder ring) {
  final box = tester.widget<DecoratedBox>(ring);
  return (box.decoration as BoxDecoration).border as Border?;
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.dark(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('FocusRing', () {
    testWidgets('draws a ring only while a descendant has keyboard focus', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          FocusRing(
            borderRadius: 10,
            child: InkWell(onTap: () {}, child: const SizedBox(width: 80)),
          ),
        ),
      );
      final ring = find.byKey(const Key('focus-ring'));

      expect(_ringBorder(tester, ring), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(_ringBorder(tester, ring)!.top.width, 2);
      expect(_ringBorder(tester, ring)!.top.color, AppColors.accent);
    });

    testWidgets('does not draw a ring for pointer focus', (tester) async {
      await tester.pumpWidget(
        _app(
          FocusRing(
            borderRadius: 10,
            child: InkWell(onTap: () {}, child: const SizedBox(width: 80)),
          ),
        ),
      );
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      addTearDown(() {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      });

      await tester.tap(find.byType(InkWell));
      await tester.pump();

      expect(_ringBorder(tester, find.byKey(const Key('focus-ring'))), isNull);
    });

    testWidgets('PosterCard shows the ring when tabbed to', (tester) async {
      await tester.pumpWidget(_app(PosterCard(title: 'Sintel', onTap: () {})));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(
        _ringBorder(tester, find.byKey(const Key('focus-ring'))),
        isNotNull,
      );
    });
  });
}
