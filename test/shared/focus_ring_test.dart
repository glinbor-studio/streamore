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

      expect(_ringBorder(tester, ring)!.top.width, 3);
      expect(_ringBorder(tester, ring)!.top.color, AppColors.text);
    });

    testWidgets('only the ring nearest the focus lights, never two', (
      tester,
    ) async {
      // A card with a ringed chip and a plain icon button inside it,
      // like a channel's quality chip or an episode's download button.
      final card = FocusNode();
      final chip = FocusNode();
      final icon = FocusNode();
      addTearDown(card.dispose);
      addTearDown(chip.dispose);
      addTearDown(icon.dispose);
      await tester.pumpWidget(
        _app(
          FocusRing(
            key: const Key('card'),
            borderRadius: 10,
            child: InkWell(
              focusNode: card,
              onTap: () {},
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FocusRing(
                    key: const Key('chip'),
                    borderRadius: 4,
                    child: InkWell(
                      focusNode: chip,
                      onTap: () {},
                      child: const SizedBox.square(dimension: 20),
                    ),
                  ),
                  IconButton(
                    focusNode: icon,
                    onPressed: () {},
                    icon: const Icon(Icons.download),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      Border? ring(String key) => _ringBorder(
        tester,
        find
            .descendant(
              of: find.byKey(Key(key)),
              matching: find.byKey(const Key('focus-ring')),
            )
            .first,
      );
      // Keyboard highlight, as after Tab.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);

      card.requestFocus();
      await tester.pump();
      expect(ring('card'), isNotNull);
      expect(ring('chip'), isNull);

      chip.requestFocus();
      await tester.pump();
      expect(ring('card'), isNull);
      expect(ring('chip'), isNotNull);

      icon.requestFocus();
      await tester.pump();
      expect(ring('card'), isNull, reason: 'the button draws its own focus');

      card.requestFocus();
      await tester.pump();
      expect(ring('card'), isNotNull);
    });

    testWidgets('lights a glow outside the focused element', (tester) async {
      await tester.pumpWidget(
        _app(
          FocusRing(
            borderRadius: 10,
            child: InkWell(
              onTap: () {},
              child: const SizedBox.square(dimension: 80),
            ),
          ),
        ),
      );
      final glow = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.foregroundPainter is FocusGlowPainter,
      );
      expect(glow, findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(
        glow,
        paints
          // Outside only: it must never cover the card.
          ..clipPath(
            pathMatcher: isPathThat(
              includes: [const Offset(-2, 40)],
              excludes: [const Offset(40, 40)],
            ),
          )
          ..rrect(color: AppColors.focusGlow),
      );
    });

    for (final (name, card) in [
      ('ChannelCard', ChannelCard(title: 'Cuatro', onTap: () {})),
      ('EpisodeCard', EpisodeCard(number: 1, title: 'Uno', onTap: () {})),
    ]) {
      testWidgets('the glow of $name is not clipped by its card', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(SizedBox(width: 400, height: 200, child: card)),
        );
        expect(
          find.ancestor(
            of: find.byKey(const Key('focus-ring')).first,
            matching: find.byType(Card),
          ),
          findsNothing,
        );
      });
    }

    testWidgets('the X of a recent channel shows the ring when focused', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            height: 240,
            child: ChannelCard(title: 'Cuatro', onTap: () {}, onRemove: () {}),
          ),
        ),
      );
      final remove = find.byKey(const Key('channel-remove'));
      final ring = find.ancestor(
        of: remove,
        matching: find.byKey(const Key('focus-ring')),
      );
      expect(ring, findsWidgets);

      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      Focus.of(tester.element(find.byIcon(Icons.close))).requestFocus();
      await tester.pump();

      expect(_ringBorder(tester, ring.first), isNotNull);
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
