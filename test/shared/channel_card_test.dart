import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/cards.dart';

Widget _card({String? logoUrl, VoidCallback? onTap}) => MaterialApp(
  theme: AppTheme.dark(),
  home: Scaffold(
    body: SizedBox(
      width: 200,
      height: 200,
      child: ChannelCard(
        title: 'Cuatro HD',
        logoUrl: logoUrl,
        onTap: onTap ?? () {},
      ),
    ),
  ),
);

void main() {
  group('ChannelCard', () {
    testWidgets('does not repeat a LIVE badge on every tile', (tester) async {
      await tester.pumpWidget(_card(logoUrl: 'https://example.test/c4.png'));

      expect(find.text('EN DIRECTO'), findsNothing);
    });

    testWidgets('shows the whole logo on a neutral surface', (tester) async {
      await tester.pumpWidget(_card(logoUrl: 'https://example.test/c4.png'));

      final artwork = tester.widget<Artwork>(find.byType(Artwork));
      expect(artwork.fit, BoxFit.contain);
      final surface = tester.widget<ColoredBox>(
        find.byKey(const Key('channel-logo-surface')),
      );
      expect(surface.color, AppColors.surfaceHigh);
    });

    testWidgets('keeps a placeholder icon when the channel has no logo', (
      tester,
    ) async {
      await tester.pumpWidget(_card());

      expect(find.byIcon(Icons.live_tv), findsOneWidget);
    });

    testWidgets('does not draw a placeholder icon over a logo', (tester) async {
      await tester.pumpWidget(_card(logoUrl: 'https://example.test/c4.png'));

      expect(find.byIcon(Icons.live_tv), findsNothing);
    });

    testWidgets(
      'removable card: X top-right, star top-left below the badge',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: ChannelCard(
                  title: 'La 1',
                  badge: 'Full HD',
                  favoriteKey: const Key('favorite-1'),
                  onToggleFavorite: () {},
                  removeKey: const Key('recent-remove-1'),
                  onRemove: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        );

        final remove = tester.getCenter(
          find.byKey(const Key('recent-remove-1')),
        );
        final star = tester.getCenter(find.byKey(const Key('favorite-1')));
        final badge = tester.getCenter(find.text('Full HD'));
        expect(remove.dx, greaterThan(150));
        expect(remove.dy, lessThan(30));
        expect(star.dx, lessThan(50));
        expect(star.dy, greaterThan(badge.dy));
      },
    );

    testWidgets(
      'plain card: star top-left below the badge, no X',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: ChannelCard(
                  title: 'La 1',
                  badge: 'Full HD',
                  isFavorite: true,
                  favoriteKey: const Key('favorite-1'),
                  onToggleFavorite: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        );

        final star = tester.getCenter(find.byKey(const Key('favorite-1')));
        final badge = tester.getCenter(find.text('Full HD'));
        expect(star.dx, lessThan(50));
        expect(star.dy, greaterThan(badge.dy));
        expect(find.byIcon(Icons.close), findsNothing);
      },
    );

    testWidgets(
      'quality chip sits bottom-right and taps separately',
      (tester) async {
        var taps = 0;
        var qualityTaps = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: ChannelCard(
                  title: 'La 1',
                  badge: 'Full HD',
                  qualityLabel: 'Full HD',
                  qualityKey: const Key('quality-1'),
                  onQualityTap: () => qualityTaps++,
                  favoriteKey: const Key('favorite-1'),
                  onToggleFavorite: () {},
                  onTap: () => taps++,
                ),
              ),
            ),
          ),
        );

        final chip = tester.getCenter(find.byKey(const Key('quality-1')));
        final star = tester.getCenter(find.byKey(const Key('favorite-1')));
        expect(find.text('Full HD ▾'), findsOneWidget);
        expect(chip.dx, greaterThan(120));
        expect(chip.dy, greaterThan(120));
        expect(star.dx, lessThan(50));

        await tester.tap(find.byKey(const Key('quality-1')));
        await tester.pump();
        expect(qualityTaps, 1);
        expect(taps, 0);
      },
    );

    testWidgets('calls onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_card(onTap: () => taps++));

      await tester.tap(find.text('Cuatro HD'));

      expect(taps, 1);
    });
  });
}
