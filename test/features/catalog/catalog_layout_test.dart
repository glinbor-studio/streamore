import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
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
  Future<List<Movie>> movies() async => [
    for (var i = 1; i <= 30; i++)
      Movie(id: i, title: 'Film $i', year: '2024', rating: 7),
  ];
}

class _Source implements TrendingSource {
  @override
  Future<List<TrendingTitle>> movies() async => const [
    TrendingTitle(tmdbId: 1, rank: 0, title: 'Film 3', year: 2024),
    TrendingTitle(tmdbId: 2, rank: 1, title: 'Film 7', year: 2024),
  ];

  @override
  Future<List<TrendingTitle>> series() async => const [];
}

/// Pumps the movies screen in a [width] x [height] window, beside a
/// [sidebar]-wide panel that stands for the navigation rail.
Future<void> _pump(
  WidgetTester tester, {
  double width = 411,
  double height = 900,
  double sidebar = 0,
  TrendingSource? source,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_Repository()),
        trendingSourceProvider.overrideWithValue(source),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              SizedBox(width: sidebar),
              const Expanded(child: MoviesScreen()),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _rowCards() => find.descendant(
  of: find.byKey(const Key('trending-row')),
  matching: find.byType(PosterCard),
);

Finder _gridCards() => find.descendant(
  of: find.byType(SliverGrid),
  matching: find.byType(PosterCard),
);

/// Leaves the home rows for the whole catalog grid.
Future<void> _browseAll(WidgetTester tester) async {
  ProviderScope.containerOf(tester.element(find.byType(MoviesScreen)))
      .read(movieQueryProvider.notifier)
      .browseAll();
  await tester.pumpAndSettle();
}

void main() {
  test('poster cards share one width rule with the grid', () {
    // A phone: three columns.
    expect(posterCardWidth(411), closeTo((411 - 32 - 24) / 3, 0.01));
    // Wider content, more columns, never wider than the grid extent.
    expect(posterCardWidth(1680), lessThanOrEqualTo(posterGridExtent(1680)));
  });

  testWidgets('grid columns follow the content width, not the window', (
    tester,
  ) async {
    await _pump(tester, width: 1500, sidebar: 800);
    await _browseAll(tester);

    final card = tester.getSize(_gridCards().first).width;
    expect(card, closeTo(posterCardWidth(700), 0.5));
  });

  for (final (name, width, sidebar) in [
    ('phone', 411.0, 0.0),
    ('wide window with a rail', 1600.0, 240.0),
  ]) {
    testWidgets('row cards match the grid cards on a $name', (tester) async {
      await _pump(tester, width: width, sidebar: sidebar, source: _Source());
      final row = tester.getSize(_rowCards().first);
      await _browseAll(tester);

      expect(row, tester.getSize(_gridCards().first));
    });
  }

  testWidgets('row cards show year and rating like the grid', (tester) async {
    await _pump(tester, source: _Source());

    expect(
      find.descendant(
        of: _rowCards().first,
        matching: find.text('2024  ·  7.0/10'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the TMDB credit sits on the Tendencias title line', (
    tester,
  ) async {
    await _pump(tester, source: _Source());

    final credit = tester.getRect(find.byKey(const Key('tmdb-attribution')));
    final title = tester.getRect(find.text('Tendencias'));
    expect(credit.center.dy, closeTo(title.center.dy, 4));
    expect(credit.left, greaterThan(title.right));
    expect(credit.bottom, lessThan(tester.getRect(_rowCards().first).top));
  });

  test('the grid title names what the grid shows, without a count', () {
    expect(catalogGridTitle(all: 'Todas las películas'), 'Todas las películas');
    expect(
      catalogGridTitle(all: 'Todas las series', category: 'Drama'),
      'Drama',
    );
    expect(
      catalogGridTitle(
        all: 'Todas las series',
        category: 'Drama',
        searching: true,
      ),
      'Resultados',
    );
  });

  testWidgets('the whole catalog grid has a title above it', (tester) async {
    await _pump(tester, source: _Source());
    await _browseAll(tester);

    final title = find.text('Todas las películas');
    expect(title, findsOneWidget);
    expect(
      tester.getRect(title).bottom,
      lessThan(tester.getRect(_gridCards().first).top),
    );
  });

  testWidgets('search and categories stay on screen while the grid scrolls', (
    tester,
  ) async {
    await _pump(tester, source: _Source());

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();

    final search = find.byType(TextFormField);
    expect(search.hitTestable(), findsOneWidget);
    expect(
      find.byKey(const Key('category-picker')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.getRect(search).top, greaterThanOrEqualTo(0));
  });
}
