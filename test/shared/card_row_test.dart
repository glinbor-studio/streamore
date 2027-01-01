import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/card_row.dart';

const _back = Key('row-back');
const _forward = Key('row-forward');

Widget _app({int count = 20, bool reduceMotion = false}) => MaterialApp(
  theme: AppTheme.dark(),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(800, 600),
      disableAnimations: reduceMotion,
    ),
    child: Scaffold(
      body: Center(
        child: SizedBox(
          height: 200,
          child: CardRow(
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => InkWell(
              key: Key('card-$i'),
              onTap: () {},
              child: const SizedBox(width: 140),
            ),
          ),
        ),
      ),
    ),
  ),
);

double _offset(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

Future<TestGesture> _hover(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(1, 1));
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(find.byType(CardRow)));
  await tester.pump();
  return mouse;
}

void main() {
  testWidgets('the arrows only show with the mouse over the row', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    expect(find.byKey(_forward), findsNothing);

    final mouse = await _hover(tester);
    expect(find.byKey(_forward), findsOneWidget);
    // Nothing to go back to at the start.
    expect(find.byKey(_back), findsNothing);

    await mouse.moveTo(const Offset(1, 1));
    await tester.pump();
    expect(find.byKey(_forward), findsNothing);
  });

  testWidgets('the arrows step aside while the keyboard is in use', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final mouse = await _hover(tester);
    expect(find.byKey(_forward), findsOneWidget);

    // The mouse stays over the row while the arrow keys walk the cards:
    // the arrows would cover the card with the focus at the edge.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.byKey(_forward), findsNothing);

    await mouse.moveBy(const Offset(5, 0));
    await tester.pump();
    expect(find.byKey(_forward), findsOneWidget);
  });

  testWidgets('the arrows move the row and disappear at each end', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await _hover(tester);

    await tester.tap(find.byKey(_forward), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final moved = _offset(tester);
    // Most of a page, so the last card seen stays in sight.
    expect(moved, inInclusiveRange(400, 799));
    expect(find.byKey(_back), findsOneWidget);

    for (var i = 0; i < 10 && tester.any(find.byKey(_forward)); i++) {
      await tester.tap(find.byKey(_forward), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(_forward), findsNothing);

    for (var i = 0; i < 10 && tester.any(find.byKey(_back)); i++) {
      await tester.tap(find.byKey(_back), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }
    expect(_offset(tester), 0);
  });

  testWidgets('a row that fits has no arrows', (tester) async {
    await tester.pumpWidget(_app(count: 2));
    await _hover(tester);
    expect(find.byKey(_forward), findsNothing);
    expect(find.byKey(_back), findsNothing);
  });

  testWidgets('touch never shows the arrows', (tester) async {
    await tester.pumpWidget(_app());
    await tester.drag(find.byType(CardRow), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(_forward), findsNothing);
    expect(find.byKey(_back), findsNothing);
  });

  testWidgets('keys and remote skip the arrows', (tester) async {
    await tester.pumpWidget(_app());
    await _hover(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    final focused = FocusManager.instance.primaryFocus!.context!;
    final card = focused.findAncestorWidgetOfExactType<InkWell>();
    expect(card?.key, const Key('card-1'));
  });

  testWidgets('with reduced motion the row jumps', (tester) async {
    await tester.pumpWidget(_app(reduceMotion: true));
    await _hover(tester);
    await tester.tap(find.byKey(_forward), kind: PointerDeviceKind.mouse);
    // A single frame: nothing slides.
    await tester.pump();
    expect(_offset(tester), greaterThan(400));
  });
}
