import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

class _Repository extends DemoCatalogRepository {
  new({this.movieCategoryList, this.movieList})
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  final List<MediaCategory>? movieCategoryList;
  final List<Movie>? movieList;

  @override
  Future<List<MediaCategory>> movieCategories() async =>
      movieCategoryList ??
      const [
        MediaCategory(id: 1, name: 'Cine Acción'),
        MediaCategory(id: 2, name: 'Cine Drama'),
        MediaCategory(id: 3, name: 'Cine Vacía'),
      ];

  @override
  Future<List<Movie>> movies() async =>
      movieList ??
      [
        Movie(id: 1, title: 'Explosión', categoryId: 1, year: '2025'),
        Movie(id: 2, title: 'Lágrimas', categoryId: 2, year: '2024'),
        Movie(id: 3, title: 'Persecución', categoryId: 1, year: '2023'),
      ];

  @override
  Future<MovieDetail> movieDetail(Movie movie) async =>
      const MovieDetail(plot: 'Una sinopsis.');

  @override
  Future<List<MediaCategory>> seriesCategories() async => const [
    MediaCategory(id: 10, name: 'Estrenos'),
    MediaCategory(id: 11, name: 'Drama'),
    MediaCategory(id: 12, name: 'Vacía'),
  ];

  @override
  Future<List<Series>> series() async => [
    Series(id: 1, title: 'Serie dramática', categoryId: 11, year: '2024'),
    Series(id: 2, title: 'Serie nueva', categoryId: 10, year: '2026'),
  ];
}

Future<void> _pump(
  WidgetTester tester, {
  _Repository? repository,
  Widget screen = const MoviesScreen(),
}) async {
  tester.view.physicalSize = const Size(411, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(
          repository ?? _Repository(),
        ),
        trendingSourceProvider.overrideWithValue(null),
      ],
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _rowTitles(WidgetTester tester) => [
  for (final row in tester.widgetList<PosterRow>(find.byType(PosterRow)))
    row.title,
];

void main() {
  testWidgets(
    'movie rows are the provider categories, with no fixed recent row',
    (tester) async {
      await _pump(tester);

      expect(find.byType(HeroBanner), findsNothing);
      // Empty categories get no row; the provider prefix is dropped.
      expect(_rowTitles(tester), ['Acción', 'Drama']);
      expect(find.text('Recién añadidas'), findsNothing);
      expect(find.byType(SliverGrid), findsNothing);
    },
  );

  testWidgets('"Ver todo" on a category row opens that category', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.byKey(const Key('see-all-1')));
    await tester.pumpAndSettle();

    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.byType(HeroBanner), findsNothing);
    final cards = tester.widgetList<PosterCard>(find.byType(PosterCard));
    expect(cards.map((c) => c.title), ['Explosión', 'Persecución']);
  });

  testWidgets(
    'without categories the recent row is the fallback and opens all',
    (tester) async {
      await _pump(
        tester,
        repository: _Repository(
          movieCategoryList: const [],
          movieList: [
            Movie(id: 1, title: 'Sin grupo uno', year: '2025'),
            Movie(id: 2, title: 'Sin grupo dos', year: '2024'),
          ],
        ),
      );

      expect(_rowTitles(tester), ['Recién añadidas']);

      await tester.tap(find.byKey(const Key('see-all-recent')));
      await tester.pumpAndSettle();

      expect(find.text('Todas las películas'), findsOneWidget);
      expect(find.byType(PosterCard), findsNWidgets(2));

      // The cross on the "Todas" button brings the home rows back.
      expect(find.text('Todas'), findsOneWidget);
      await tester.tap(find.byKey(const Key('category-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('see-all-recent')), findsOneWidget);
    },
  );

  testWidgets('series rows follow the provider order, estrenos first as sent', (
    tester,
  ) async {
    await _pump(tester, screen: const SeriesScreen());

    expect(_rowTitles(tester), ['Estrenos', 'Drama']);
    expect(find.text('Recién añadidas'), findsNothing);

    await tester.tap(find.byKey(const Key('see-all-10')));
    await tester.pumpAndSettle();

    expect(find.byType(SliverGrid), findsOneWidget);
    final cards = tester.widgetList<PosterCard>(find.byType(PosterCard));
    expect(cards.map((c) => c.title), ['Serie nueva']);
  });

  testWidgets('"Todas" in the picker opens the whole catalog grid', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-all')));
    await tester.pumpAndSettle();

    expect(find.text('Todas las películas'), findsOneWidget);
    expect(find.byType(PosterCard), findsNWidgets(3));

    await tester.tap(find.byKey(const Key('category-clear')));
    await tester.pumpAndSettle();
    expect(_rowTitles(tester), ['Acción', 'Drama']);
  });
}
