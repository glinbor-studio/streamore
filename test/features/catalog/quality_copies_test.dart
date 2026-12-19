import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/library_toggle.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movie_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_detail_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/data/prefs_watched_repository.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/shared/widgets/cards.dart';

import '../../app/download_fakes.dart';

final _series = [
  Series(id: 10, title: 'Dexter (2006)'),
  Series(id: 11, title: '[4K] Dexter'),
  Series(id: 12, title: 'Nocturno'),
];

final _movies = [
  Movie(id: 1, title: 'Tiempo de victoria (2025)', year: '2025'),
  Movie(id: 2, title: '[4K] Tiempo de victoria'),
  Movie(id: 3, title: 'Klara y el Sol'),
];

class _Repository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<Movie>> movies() async => _movies;

  @override
  Future<List<Series>> series() async => _series;

  @override
  Future<SeriesDetail> seriesDetail(Series series) async =>
      SeriesDetail(series: series, episodesBySeason: const {});

  @override
  Future<MovieDetail> movieDetail(Movie movie) async => const MovieDetail();
}

void main() {
  late FakeDownloads fake;
  setUp(() => fake = FakeDownloads());

  List<Override> overrides() => [
    catalogRepositoryProvider.overrideWithValue(_Repository()),
    trendingSourceProvider.overrideWithValue(null),
    downloadManagerProvider.overrideWithValue(fake.manager),
    progressRepositoryProvider.overrideWithValue(
      PrefsProgressRepository(reader: Future.value, writer: (_) async {}),
    ),
    watchedRepositoryProvider.overrideWithValue(
      PrefsWatchedRepository(reader: Future.value, writer: (_) async {}),
    ),
    libraryRepositoryProvider.overrideWithValue(
      PrefsLibraryRepository(reader: Future.value, writer: (_) async {}),
    ),
  ];

  Future<void> pump(WidgetTester tester, Widget home) async {
    await fake.manager.init();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: MaterialApp(home: Scaffold(body: home)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('copies of one film share a single card with its quality', (
    tester,
  ) async {
    await pump(tester, const MoviesScreen());

    final cards = tester.widgetList<PosterCard>(find.byType(PosterCard));
    expect(cards.map((c) => c.title), ['Tiempo de victoria', 'Klara y el Sol']);
    expect(cards.first.badge, '4K');
    expect(cards.last.badge, isNull);
    expect(cards.first.subtitle, '2025');
  });

  testWidgets('the detail page lets you pick the quality', (tester) async {
    await pump(tester, MovieDetailScreen(movie: _movies[1]));

    expect(find.text('Tiempo de victoria'), findsOneWidget);
    final uhd = find.byKey(const Key('quality-2'));
    final standard = find.byKey(const Key('quality-1'));
    expect(tester.widget<ChoiceChip>(uhd).selected, isTrue);
    expect(find.descendant(of: uhd, matching: find.text('4K')), findsOne);
    expect(
      find.descendant(of: standard, matching: find.text('Estándar')),
      findsOne,
    );
    expect(
      tester.widget<LibraryToggleButton>(find.byType(LibraryToggleButton)).id,
      2,
    );

    await tester.tap(standard);
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(standard).selected, isTrue);
    expect(
      tester.widget<LibraryToggleButton>(find.byType(LibraryToggleButton)).id,
      1,
    );
  });

  testWidgets('a film with one copy shows no quality picker', (tester) async {
    await pump(tester, MovieDetailScreen(movie: _movies[2]));

    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('copies of one series share a card and a version picker', (
    tester,
  ) async {
    await pump(tester, const SeriesScreen());

    final cards = tester.widgetList<PosterCard>(find.byType(PosterCard));
    expect(cards.map((c) => c.title), ['Dexter', 'Nocturno']);
    expect(cards.first.badge, '4K');

    await tester.ensureVisible(find.byType(PosterCard).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PosterCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    expect(
      tester.widget<ChoiceChip>(find.byKey(const Key('quality-11'))).selected,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('quality-10')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SeriesDetailScreen>(find.byType(SeriesDetailScreen))
          .series
          .id,
      10,
    );
  });
}
