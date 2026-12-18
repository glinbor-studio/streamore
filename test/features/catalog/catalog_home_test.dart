import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

class _Repository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<MediaCategory>> movieCategories() async => const [
    MediaCategory(id: 1, name: 'Cine Acción'),
    MediaCategory(id: 2, name: 'Cine Drama'),
    MediaCategory(id: 3, name: 'Cine Vacía'),
  ];

  @override
  Future<List<Movie>> movies() async => [
    Movie(id: 1, title: 'Explosión', categoryId: 1, year: '2025'),
    Movie(id: 2, title: 'Lágrimas', categoryId: 2, year: '2024'),
    Movie(id: 3, title: 'Persecución', categoryId: 1, year: '2023'),
  ];

  @override
  Future<MovieDetail> movieDetail(Movie movie) async =>
      const MovieDetail(plot: 'Una sinopsis.');
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(411, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_Repository()),
        trendingSourceProvider.overrideWithValue(null),
      ],
      child: const MaterialApp(home: Scaffold(body: MoviesScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _rowTitles(WidgetTester tester) => [
  for (final row in tester.widgetList<PosterRow>(find.byType(PosterRow)))
    row.title,
];

void main() {
  testWidgets('the home shows a featured title and one row per category', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byType(HeroBanner), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HeroBanner),
        matching: find.text('Explosión'),
      ),
      findsOneWidget,
    );
    expect(find.text('Más información'), findsOneWidget);
    // Empty categories get no row; the provider prefix is dropped.
    expect(_rowTitles(tester), ['Recién añadidas', 'Acción', 'Drama']);
    expect(find.byType(SliverGrid), findsNothing);
  });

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

  testWidgets('"Ver todo" on the recent row opens the whole catalog', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.byKey(const Key('see-all-recent')));
    await tester.pumpAndSettle();

    expect(find.text('Todas las películas'), findsOneWidget);
    expect(find.byType(PosterCard), findsNWidgets(3));

    // "Todos" brings the home back.
    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    expect(find.byType(HeroBanner), findsOneWidget);
  });

  testWidgets('the featured title leaves room for rows on a short screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogRepositoryProvider.overrideWithValue(_Repository()),
          trendingSourceProvider.overrideWithValue(null),
        ],
        child: const MaterialApp(home: Scaffold(body: MoviesScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(HeroBanner)).height,
      lessThanOrEqualTo(400 * 0.6),
    );
  });
}
