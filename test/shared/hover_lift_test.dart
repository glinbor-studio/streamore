import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';

Widget _app(Widget card) => MaterialApp(
  theme: AppTheme.dark(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 200, height: 400, child: card)),
  ),
);

double _scaleOf(WidgetTester tester, Type card) => tester
    .widget<AnimatedScale>(
      find.descendant(
        of: find.byType(card),
        matching: find.byType(AnimatedScale),
      ),
    )
    .scale;

Future<void> _hoverOverAndAway(
  WidgetTester tester,
  Widget card,
  Type type,
) async {
  await tester.pumpWidget(_app(card));
  expect(_scaleOf(tester, type), 1);

  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(1, 1));
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(find.byType(type)));
  await tester.pump();
  expect(_scaleOf(tester, type), greaterThan(1));

  await mouse.moveTo(const Offset(1, 1));
  await tester.pump();
  expect(_scaleOf(tester, type), 1);
}

void main() {
  testWidgets('a poster lifts while the mouse is over it', (tester) async {
    await _hoverOverAndAway(
      tester,
      PosterCard(title: 'Sintel', onTap: () {}),
      PosterCard,
    );
  });

  testWidgets('a channel lifts while the mouse is over it', (tester) async {
    await _hoverOverAndAway(
      tester,
      ChannelCard(title: 'Cuatro HD', onTap: () {}),
      ChannelCard,
    );
  });

  testWidgets('a hovered poster lifts with a shadow, without the outline '
      'and glow of the focus', (tester) async {
    await tester.pumpWidget(_app(PosterCard(title: 'Sintel', onTap: () {})));

    BoxDecoration lift() =>
        tester
                .widget<DecoratedBox>(find.byKey(const Key('hover-glow')))
                .decoration
            as BoxDecoration;
    expect(lift().boxShadow, isNull);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(PosterCard)));
    await tester.pump();

    expect(lift().border, isNull);
    expect(lift().boxShadow, isNotEmpty);
    for (final shadow in lift().boxShadow!) {
      expect(shadow.color.b, lessThan(0.1), reason: 'a dark shadow, not blue');
    }
  });
}
