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

    testWidgets('removable card: X top-right, star in the top-left corner', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: ChannelCard(
                title: 'La 1',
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

      final remove = tester.getCenter(find.byKey(const Key('recent-remove-1')));
      final star = tester.getCenter(find.byKey(const Key('favorite-1')));
      expect(remove.dx, greaterThan(150));
      expect(remove.dy, lessThan(30));
      expect(star.dx, lessThan(50));
      expect(star.dy, lessThan(30));
    });

    testWidgets('plain card: star top-left corner, no X or fixed badge', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: ChannelCard(
                title: 'La 1',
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
      expect(star.dx, lessThan(50));
      expect(star.dy, lessThan(30));
      expect(find.byIcon(Icons.close), findsNothing);
    });

    testWidgets('quality chip sits bottom-right and taps separately', (
      tester,
    ) async {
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
      expect(find.text('Full HD'), findsOneWidget);
      expect(find.byIcon(Icons.expand_more), findsOneWidget);
      // Selector aesthetic, like the "Categorías" picker: translucent
      // light fill, never a black pill.
      final chipMaterial = tester.widget<Material>(
        find.byKey(const Key('quality-1')),
      );
      expect(chipMaterial.color, isNot(Colors.black));
      expect(chipMaterial.color!.a, lessThan(0.2));
      // Fully inside the logo area, clear of the title strip line.
      final chipRect = tester.getRect(find.byKey(const Key('quality-1')));
      final titleRect = tester.getRect(find.text('La 1'));
      expect(chipRect.bottom, lessThan(titleRect.top));
      final chipSize = tester.getSize(find.byKey(const Key('quality-1')));
      expect(chipSize.height, lessThan(24));
      expect(chipSize.width, lessThan(120));
      expect(chip.dx, greaterThan(120));
      expect(chip.dy, greaterThan(120));
      expect(star.dx, lessThan(50));

      await tester.tap(find.byKey(const Key('quality-1')));
      await tester.pump();
      expect(qualityTaps, 1);
      expect(taps, 0);
    });

    testWidgets('calls onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_card(onTap: () => taps++));

      await tester.tap(find.text('Cuatro HD'));

      expect(taps, 1);
    });
  });
}
