import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/cards.dart';

/// WCAG 2.x contrast ratio between two opaque colors.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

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
      final surface = tester.widget<DecoratedBox>(
        find.byKey(const Key('channel-logo-surface')),
      );
      final gradient =
          (surface.decoration as BoxDecoration).gradient! as RadialGradient;
      expect(gradient.colors.last, AppColors.surfaceHigh);
    });

    testWidgets('a soft light behind the logo lets dark logos show', (
      tester,
    ) async {
      await tester.pumpWidget(_card(logoUrl: 'https://example.test/c4.png'));

      final surface = tester.widget<DecoratedBox>(
        find.byKey(const Key('channel-logo-surface')),
      );
      final centre =
          ((surface.decoration as BoxDecoration).gradient! as RadialGradient)
              .colors
              .first;
      // A black logo reads on it, and a white one still stands out.
      expect(_contrast(centre, Colors.black), greaterThanOrEqualTo(3));
      expect(_contrast(centre, Colors.white), greaterThanOrEqualTo(4.5));
    });

    testWidgets('the logo stays clear of the quality chip and the X', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Center(
              // The size of the recent cards.
              child: SizedBox(
                width: 160,
                height: 126,
                child: ChannelCard(
                  title: 'La 1',
                  logoUrl: 'https://example.test/la1.png',
                  qualityLabel: 'Full HD',
                  onQualityTap: () {},
                  onRemove: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );

      final logo = tester.getRect(find.byType(Artwork));
      final chip = tester.getRect(find.byKey(const Key('channel-quality')));
      final remove = tester.getRect(find.byKey(const Key('channel-remove')));
      expect(logo.overlaps(chip), isFalse);
      expect(logo.overlaps(remove), isFalse);
      expect(logo.height, greaterThanOrEqualTo(12));
    });

    testWidgets('keeps a placeholder icon when the channel has no logo', (
      tester,
    ) async {
      await tester.pumpWidget(_card());

      expect(find.byIcon(Icons.live_tv), findsOneWidget);
    });

    testWidgets('the placeholder icon stays clear of the quality chip', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Center(
              // The size of the recent cards.
              child: SizedBox(
                width: 160,
                height: 126,
                child: ChannelCard(
                  title: 'La 1',
                  qualityLabel: 'Full HD',
                  onQualityTap: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );

      final icon = tester.getRect(find.byIcon(Icons.live_tv));
      final chip = tester.getRect(find.byKey(const Key('channel-quality')));
      expect(icon.overlaps(chip), isFalse);
      // The test font is taller than the real one and leaves less room.
      expect(icon.height, greaterThanOrEqualTo(16));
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
      // Bottom of the logo area, above the taller title+programme strip.
      expect(chip.dy, greaterThan(100));
      expect(star.dx, lessThan(50));

      await tester.tap(find.byKey(const Key('quality-1')));
      await tester.pump();
      expect(qualityTaps, 1);
      expect(taps, 0);
    });

    testWidgets('programme line and progress sit under the title', (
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
                programmeLabel: '20:00–21:00 · Telediario',
                programmeProgress: 0.5,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('20:00–21:00 · Telediario'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('channel-programme-progress')),
      );
      expect(bar.value, 0.5);
      final labelRect = tester.getRect(find.text('20:00–21:00 · Telediario'));
      final titleRect = tester.getRect(find.text('La 1'));
      expect(labelRect.top, greaterThan(titleRect.bottom));
    });

    testWidgets('programme area is reserved without a programme', (
      tester,
    ) async {
      await tester.pumpWidget(_card());
      final without = tester.getRect(find.text('Cuatro HD'));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: ChannelCard(
                title: 'Cuatro HD',
                programmeLabel: '20:00–21:00 · Noticias',
                programmeProgress: 0.25,
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      final withProgramme = tester.getRect(find.text('Cuatro HD'));

      // Same title position either way: the layout does not jump when
      // the guide arrives.
      expect(withProgramme.top, without.top);
      expect(
        find.byKey(const Key('channel-programme-progress')),
        findsOneWidget,
      );
    });

    testWidgets('calls onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_card(onTap: () => taps++));

      await tester.tap(find.text('Cuatro HD'));

      expect(taps, 1);
    });
  });
}
