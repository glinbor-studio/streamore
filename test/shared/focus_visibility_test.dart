import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/focus_visibility.dart';

Widget _app({Future<bool> Function()? televisionLoader}) => FocusVisibility(
  televisionLoader: televisionLoader,
  builder: (context, ringVisible) => MaterialApp(
    theme: AppTheme.dark(focusRingVisible: ringVisible),
    home: Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              autofocus: true,
              onPressed: () {},
              child: const Text('Reproducir'),
            ),
            FocusRing(
              borderRadius: 8,
              child: InkWell(
                onTap: () {},
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

BorderSide? _filledSide(WidgetTester tester) {
  final context = tester.element(find.byType(FilledButton));
  final style = Theme.of(context).filledButtonTheme.style!;
  return style.side!.resolve(<WidgetState>{WidgetState.focused});
}

Border? _cardRing(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(find.byKey(const Key('focus-ring')));
  return (box.decoration as BoxDecoration).border as Border?;
}

void main() {
  group('FocusVisibility', () {
    testWidgets('no ring on the initial focus, ring after an arrow key', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await tester.pump();

      // The autofocused filled button would show the blue ring here.
      expect(_filledSide(tester), isNull);
      expect(_cardRing(tester), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      expect(_filledSide(tester)?.color, AppColors.accent);
    });

    testWidgets('a tap hides the ring again', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_filledSide(tester), isNotNull);

      await tester.tap(find.byType(InkWell).last);
      await tester.pumpAndSettle();

      expect(_filledSide(tester), isNull);
      expect(_cardRing(tester), isNull);
    });

    testWidgets('on a television the ring shows from the start', (
      tester,
    ) async {
      await tester.pumpWidget(_app(televisionLoader: () async => true));
      await tester.pumpAndSettle();

      expect(_filledSide(tester)?.color, AppColors.accent);
    });
  });
}
