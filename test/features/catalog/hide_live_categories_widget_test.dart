import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/live_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';

class _Repository extends DemoCatalogRepository {
  new()
    : super(
        () =>
            Future.syncValue(File('assets/demo/demo.json').readAsStringSync()),
      );

  @override
  Future<List<MediaCategory>> liveCategories() async => const [
    MediaCategory(id: 1, name: 'Noticias'),
    MediaCategory(id: 2, name: 'Deportes'),
    MediaCategory(id: 3, name: 'Cine'),
    MediaCategory(id: 4, name: 'Internacional'),
  ];

  @override
  Future<EpgGuide> liveGuide() async => EpgGuide.empty;

  @override
  Future<List<LiveChannel>> liveChannels() async => [
    LiveChannel(id: 1, title: 'Canal 24', categoryId: 1),
    LiveChannel(id: 2, title: 'Gol TV', categoryId: 2),
    LiveChannel(id: 3, title: 'Cine Clásico', categoryId: 3),
    LiveChannel(id: 4, title: 'Mundo', categoryId: 4),
    LiveChannel(
      id: 5,
      title: 'Gol Mundo',
      categoryId: 2,
      categoryIds: const [2, 4],
    ),
  ];
}

String? _hiddenBlob;

Future<void> _pump(WidgetTester tester, {String? channelPrefs}) async {
  tester.view.physicalSize = const Size(411, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _hiddenBlob = null;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_Repository()),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () => Future.syncValue(channelPrefs),
            writer: (_) async {},
          ),
        ),
        hiddenLiveCategoriesRepositoryProvider.overrideWithValue(
          PrefsHiddenLiveCategoriesRepository(
            reader: () => Future.syncValue(_hiddenBlob),
            writer: (value) async => _hiddenBlob = value,
          ),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: LiveScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _cardTitles(WidgetTester tester) => [
  for (final card in tester.widgetList<ChannelCard>(find.byType(ChannelCard)))
    card.title,
];

Future<void> _openHidePanel(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('category-picker')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('category-hide')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('category-hide')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('hide-categories-sheet')), findsOneWidget);
}

Future<void> _toggleCategory(WidgetTester tester, int id) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(Key('hide-category-$id')),
      matching: find.byType(Switch),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _closePanel(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Cerrar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('hiding a category cleans the grid and the picker', (
    tester,
  ) async {
    await _pump(tester, channelPrefs: '{"favorites":[4],"recent":[3]}');
    expect(find.byKey(const Key('hidden-categories-note')), findsNothing);

    await _openHidePanel(tester);
    await _toggleCategory(tester, 3);
    await _toggleCategory(tester, 4);
    await _closePanel(tester);

    // The grid lost Cine and Mundo; Gol Mundo stays through Deportes.
    // Favourites (Mundo) and Recents (Cine Clásico) still show them.
    final titles = _cardTitles(tester);
    expect(titles.where((t) => t == 'Cine Clásico'), hasLength(1));
    expect(titles.where((t) => t == 'Mundo'), hasLength(1));
    expect(titles, contains('Gol Mundo'));
    expect(find.text('2 categorías ocultas'), findsOneWidget);
    expect(_hiddenBlob, '{"demo":[3,4]}');

    // The picker no longer offers the hidden categories.
    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('category-3')), findsNothing);
    expect(find.byKey(const Key('category-4')), findsNothing);
    expect(find.byKey(const Key('category-hide')), findsOneWidget);
  });

  testWidgets('search still finds channels of hidden categories', (
    tester,
  ) async {
    await _pump(tester);
    await _openHidePanel(tester);
    await _toggleCategory(tester, 3);
    await _closePanel(tester);
    expect(_cardTitles(tester), isNot(contains('Cine Clásico')));

    await tester.enterText(find.byType(TextFormField).first, 'cine clasico');
    await tester.pumpAndSettle();

    expect(_cardTitles(tester), ['Cine Clásico']);
  });

  testWidgets('hiding the selected category returns to Todas', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('category-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-2')));
    await tester.pumpAndSettle();
    expect(_cardTitles(tester), ['Gol TV', 'Gol Mundo']);

    await _openHidePanel(tester);
    await _toggleCategory(tester, 2);
    await _closePanel(tester);

    expect(find.text('Categorías'), findsOneWidget);
    expect(find.text('Todos los canales'), findsOneWidget);
    // Gol TV is gone; Gol Mundo stays through Internacional.
    expect(_cardTitles(tester), [
      'Canal 24',
      'Cine Clásico',
      'Mundo',
      'Gol Mundo',
    ]);
  });

  testWidgets('hiding every category shows an empty state with a way out', (
    tester,
  ) async {
    await _pump(tester);
    await _openHidePanel(tester);
    for (final id in [1, 2, 3, 4]) {
      await _toggleCategory(tester, id);
    }
    await _closePanel(tester);

    expect(find.text('Todas las categorías están ocultas.'), findsOneWidget);
    expect(find.text('4 categorías ocultas'), findsOneWidget);

    await tester.tap(find.text('Mostrar todas'));
    await tester.pumpAndSettle();

    expect(_cardTitles(tester), hasLength(5));
    expect(find.byKey(const Key('hidden-categories-note')), findsNothing);
  });

  testWidgets('the panel search narrows and Mostrar todas resets', (
    tester,
  ) async {
    await _pump(tester);
    await _openHidePanel(tester);
    await _toggleCategory(tester, 3);

    await tester.enterText(
      find.byKey(const Key('hide-category-search')),
      'dep',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hide-category-2')), findsOneWidget);
    expect(find.byKey(const Key('hide-category-3')), findsNothing);

    await tester.tap(find.byKey(const Key('hide-categories-show-all')));
    await tester.pumpAndSettle();
    await _closePanel(tester);

    expect(_cardTitles(tester), hasLength(5));
    expect(find.byKey(const Key('hidden-categories-note')), findsNothing);
  });
}
