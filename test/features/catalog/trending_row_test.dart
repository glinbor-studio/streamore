import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/trending.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';

class _Repository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<Movie>> movies() async => [
    Movie(id: 1, title: 'Quiet film', year: '2020'),
    Movie(id: 2, title: '[4K] Wicked (2024)', year: '2024'),
    Movie(id: 3, title: 'Gladiator II (2024)', year: '2024'),
  ];

  @override
  Future<List<Series>> series() async => [
    Series(id: 1, title: 'Old show', year: '2010'),
    Series(id: 2, title: 'The Bear (2025)', year: '2025'),
  ];
}

class _Source implements TrendingSource {
  new({this.fail = false});

  final bool fail;

  @override
  Future<List<TrendingTitle>> movies() async {
    if (fail) throw Exception('offline');
    return const [
      TrendingTitle(tmdbId: 1, rank: 0, title: 'Gladiator II', year: 2024),
      TrendingTitle(tmdbId: 2, rank: 1, title: 'Wicked', year: 2024),
      TrendingTitle(tmdbId: 3, rank: 2, title: 'Not in the catalog'),
    ];
  }

  @override
  Future<List<TrendingTitle>> series() async => const [
    TrendingTitle(
      tmdbId: 4,
      rank: 0,
      title: 'El oso',
      originalTitle: 'The Bear',
      year: 2022,
    ),
  ];
}

class _SlowSource extends _Source {
  final gate = Completer<void>();

  @override
  Future<List<TrendingTitle>> movies() async {
    await gate.future;
    return await super.movies();
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  TrendingSource? source,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_Repository()),
        trendingSourceProvider.overrideWithValue(source),
      ],
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _rowCards() => find.descendant(
  of: find.byKey(const Key('trending-row')),
  matching: find.byType(PosterCard),
);

List<String> _rowTitles(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(_rowCards())) card.title,
];

void main() {
  testWidgets('movies show the trending titles of the catalog, in order', (
    tester,
  ) async {
    await _pump(tester, const MoviesScreen(), source: _Source());

    expect(find.text('Tendencias'), findsOneWidget);
    expect(_rowTitles(tester), ['Gladiator II', 'Wicked']);
    expect(tester.widgetList<PosterCard>(_rowCards()).map((c) => c.badge), [
      null,
      '4K',
    ]);
    expect(find.byKey(const Key('tmdb-attribution')), findsOneWidget);
  });

  testWidgets('each trending card shows its place beside it', (tester) async {
    await _pump(tester, const MoviesScreen(), source: _Source());

    for (var i = 0; i < 2; i++) {
      final rank = find.byKey(Key('trending-rank-${i + 1}'));
      expect(tester.widget<Text>(rank).data, '${i + 1}');
      final card = tester.getRect(_rowCards().at(i));
      final number = tester.getRect(rank);
      // Netflix style: beside its poster, never over the artwork.
      expect(number.center.dx, lessThan(card.left));
      expect(number.right, lessThan(card.left + card.width * 0.15));
      expect(number.bottom, lessThanOrEqualTo(card.top + card.width * 1.5 + 1));
    }
  });

  testWidgets('back to the first card, its place is on screen too', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, const MoviesScreen(), source: _Source());
    final row = find.descendant(
      of: find.byKey(const Key('trending-row')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(row).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const Key('trending-rank-1'))).left,
      lessThan(0),
    );

    // What the arrow keys do: focus the card and bring it into view.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final card = _rowCards().first;
    final inner = find.descendant(
      of: find.descendant(of: card, matching: find.byType(InkWell)).first,
      matching: find.byType(Stack),
    );
    Focus.of(tester.element(inner.first)).requestFocus();
    await tester.pump();
    Scrollable.ensureVisible(
      tester.element(card),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(const Key('trending-rank-1'))).left,
      greaterThanOrEqualTo(0),
    );
  });

  testWidgets('the row credits TMDB with its logo and notice', (tester) async {
    await _pump(tester, const MoviesScreen(), source: _Source());

    final logo = find.descendant(
      of: find.byKey(const Key('tmdb-attribution')),
      matching: find.byType(SvgPicture),
    );
    expect(logo, findsOneWidget);
    expect(find.bySemanticsLabel('TMDB'), findsWidgets);

    await tester.ensureVisible(find.byKey(const Key('tmdb-attribution')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tmdb-attribution')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no está respaldado'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SvgPicture),
      ),
      findsOneWidget,
    );
  });

  testWidgets('series show the trending shows of the catalog', (tester) async {
    await _pump(tester, const SeriesScreen(), source: _Source());

    expect(_rowTitles(tester), ['The Bear']);
  });

  testWidgets('without a TMDB token there is no trending row', (tester) async {
    await _pump(tester, const MoviesScreen());

    expect(find.byKey(const Key('trending-row')), findsNothing);
    expect(find.byType(PosterCard), findsWidgets);
  });

  testWidgets('a failing source hides the row and keeps the grid', (
    tester,
  ) async {
    await _pump(tester, const MoviesScreen(), source: _Source(fail: true));

    expect(find.byKey(const Key('trending-row')), findsNothing);
    expect(find.byType(PosterCard), findsWidgets);
  });

  testWidgets('searching hides the trending row', (tester) async {
    await _pump(tester, const MoviesScreen(), source: _Source());

    await tester.enterText(find.byType(TextField), 'quiet');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('trending-row')), findsNothing);
  });

  testWidgets('a skeleton reserves the row height while loading', (
    tester,
  ) async {
    final source = _SlowSource();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogRepositoryProvider.overrideWithValue(_Repository()),
          trendingSourceProvider.overrideWithValue(source),
        ],
        child: const MaterialApp(home: Scaffold(body: MoviesScreen())),
      ),
    );
    // The catalog is in, trending is not: the skeleton holds the height.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('trending-row-skeleton')), findsOneWidget);
    expect(find.byKey(const Key('trending-row')), findsNothing);
    final skeletonHeight = tester
        .getSize(find.byKey(const Key('trending-row-skeleton')))
        .height;

    source.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('trending-row-skeleton')), findsNothing);
    expect(find.byKey(const Key('trending-row')), findsOneWidget);
    // Same height before and after: the shelves below never moved.
    expect(
      tester.getSize(find.byKey(const Key('trending-row'))).height,
      skeletonHeight,
    );
  });

  testWidgets('without a source there is no skeleton either', (tester) async {
    await _pump(tester, const MoviesScreen());

    expect(find.byKey(const Key('trending-row-skeleton')), findsNothing);
  });
}
