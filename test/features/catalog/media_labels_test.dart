import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/media_labels.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';

void main() {
  group('durationLabel', () {
    test('turns a clock into minutes', () {
      expect(durationLabel('00:27:00'), '27 min');
      expect(durationLabel('00:05:30'), '6 min');
    });

    test('keeps hours when there are some', () {
      expect(durationLabel('01:30:05'), '1 h 30 min');
      expect(durationLabel('02:00:00'), '2 h');
    });

    test('leaves anything else untouched', () {
      expect(durationLabel('95 min'), '95 min');
      expect(durationLabel(null), isNull);
      expect(durationLabel('  '), isNull);
    });
  });

  group('spacedList', () {
    test('adds the missing space after commas', () {
      expect(
        spacedList('Bret Iwan,Kaitlyn Robrock'),
        'Bret Iwan, Kaitlyn Robrock',
      );
      expect(spacedList('A , B,  C'), 'A, B, C');
    });

    test('keeps null and blanks', () {
      expect(spacedList(null), isNull);
      expect(spacedList(' '), isNull);
    });
  });

  group('cleanEpisodeTitle', () {
    test('drops the series name and the SxxExx code', () {
      expect(
        cleanEpisodeTitle('Trinity (2026) S01E01 - El buque ante todo'),
        'El buque ante todo',
      );
      expect(
        cleanEpisodeTitle(
          'Percy Jackson y los dioses del Olimpo (2023) S01E02 - Me convierto',
        ),
        'Me convierto',
      );
    });

    test('keeps titles that have nothing to clean', () {
      expect(cleanEpisodeTitle('Episodio 3'), 'Episodio 3');
      expect(cleanEpisodeTitle('S01E01'), 'S01E01');
      expect(cleanEpisodeTitle('Piloto - Parte 1'), 'Piloto - Parte 1');
    });
  });

  group('genreList', () {
    test('splits on slashes and commas', () {
      expect(genreList('Animación / Familia, Comedia'), [
        'Animación',
        'Familia',
        'Comedia',
      ]);
      expect(genreList(null), isEmpty);
    });

    test('shows the usual English genres in Spanish, once each', () {
      expect(genreList('Sci-Fi & Fantasy, Action & Adventure, Drama'), [
        'Ciencia ficción y fantasía',
        'Acción y aventura',
        'Drama',
      ]);
      expect(genreList('comedy / Comedia, Kids'), ['Comedia', 'Infantil']);
      expect(genreList('War & Politics, Thriller'), [
        'Bélica y política',
        'Suspense',
      ]);
    });

    test('keeps a genre it does not know as it comes', () {
      expect(genreList('Anime, Drama'), ['Anime', 'Drama']);
    });
  });

  group('MovieDetailScreen', () {
    final movie = Movie(id: 1, title: 'Mickey', year: '2025', rating: 8);

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            movieDetailProvider(movie).overrideWith(
              (ref) async => const MovieDetail(
                genre: 'Animación / Familia / Comedia',
                duration: '27 min',
                cast: 'Bret Iwan, Tony Anselmo',
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: MovieDetailScreen(movie: movie),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows genres as chips instead of a slash line', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('Animación'), findsOneWidget);
      expect(find.text('Familia'), findsOneWidget);
      expect(find.textContaining(' / '), findsNothing);
      expect(find.textContaining('27 min'), findsOneWidget);
    });

    testWidgets('the backdrop keeps the top of the image, where faces are', (
      tester,
    ) async {
      await pump(tester);

      final backdrop = tester.widget<Artwork>(find.byType(Artwork).first);
      expect(backdrop.alignment, Alignment.topCenter);
    });

    testWidgets('the back button has a scrim and a 48 px target', (
      tester,
    ) async {
      await pump(tester);

      final back = find.byKey(const Key('detail-back'));
      expect(back, findsOneWidget);
      final size = tester.getSize(back);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('the synopsis keeps a readable line width on a wide window', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1600, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final longMovie = Movie(
        id: 2,
        title: 'Long',
        plot: List.filled(60, 'palabra').join(' '),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            movieDetailProvider(longMovie)
                .overrideWith((ref) async => const MovieDetail()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: MovieDetailScreen(movie: longMovie),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final plot = find.textContaining('palabra');
      expect(tester.getSize(plot).width, lessThanOrEqualTo(800));
    });
  });
}
