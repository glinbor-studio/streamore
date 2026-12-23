import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/live_categories.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/live_screen.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/layout.dart';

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
  ];

  @override
  Future<EpgGuide> liveGuide() {
    _guideCalls++;
    if (_guideFailures > 0) {
      _guideFailures--;
      return Future.error(StateError('no guide yet'));
    }
    final gate = _guideGate;
    if (gate != null) return gate.future;
    final guide = _guide;
    if (guide == null) return Future.error(StateError('no guide'));
    return Future.syncValue(guide);
  }

  @override
  Future<List<LiveChannel>> liveChannels() async => [
    LiveChannel(id: 1, title: 'Canal 24', categoryId: 1),
    LiveChannel(id: 2, title: 'Gol TV', categoryId: 2, epgChannelId: 'gol.es'),
    LiveChannel(id: 3, title: 'Cine Clásico', categoryId: 3),
    ..._extra,
  ];
}

List<LiveChannel> _extra = const [];

/// When set, the guide waits for it (a slow XMLTV download).
Completer<EpgGuide>? _guideGate;

/// Guide calls so far, and failures left before it succeeds.
int _guideCalls = 0;
int _guideFailures = 0;

/// Guide the fake repository serves; null makes it fail.
EpgGuide _defaultGuide() => EpgGuide({
  'gol.es': [
    EpgProgramme(
      channelId: 'gol.es',
      title: 'Partido en directo',
      start: DateTime.now().subtract(const Duration(minutes: 30)),
      end: DateTime.now().add(const Duration(minutes: 30)),
    ),
  ],
});

EpgGuide? _guide = _defaultGuide();

Future<String?> _blob = Future.syncValue(null);

String? _written;

Future<void> _pump(WidgetTester tester, {String? stored}) async {
  tester.view.physicalSize = const Size(411, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _blob = Future.syncValue(stored);
  _written = null;
  _guideCalls = 0;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(_Repository()),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () => _written == null ? _blob : Future.syncValue(_written),
            writer: (value) async => _written = value,
          ),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: LiveScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<List<String>> _panelLabels(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('category-picker')));
  await tester.pumpAndSettle();
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: find.byType(GridView), matching: find.byType(Text)),
    ))
      text.data!,
  ];
}

Finder _rowCards(String title) => find.descendant(
  of: find.byKey(Key('channel-row-$title')),
  matching: find.byType(ChannelCard),
);

void main() {
  testWidgets('sports categories come first in the category panel', (
    tester,
  ) async {
    await _pump(tester);

    expect((await _panelLabels(tester)).take(3), [
      'Todas',
      'Deportes',
      'Noticias',
    ]);
  });

  test('sports categories are recognised in several spellings', () {
    final names = [
      for (final c in sportsFirst(const [
        MediaCategory(id: 1, name: 'ES| NOTICIAS'),
        MediaCategory(id: 2, name: 'ES| FÚTBOL'),
        MediaCategory(id: 3, name: 'Cine'),
        MediaCategory(id: 4, name: 'DAZN F1'),
        MediaCategory(id: 5, name: 'Sports UK'),
      ]))
        c.name,
    ];
    expect(names, [
      'ES| FÚTBOL',
      'DAZN F1',
      'Sports UK',
      'ES| NOTICIAS',
      'Cine',
    ]);
  });

  testWidgets('starring a channel adds it to a Favoritos row', (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('channel-row-Favoritos')), findsNothing);

    await tester.tap(find.byKey(const Key('favorite-2')));
    await tester.pumpAndSettle();

    expect(_rowCards('Favoritos'), findsOneWidget);
    expect(tester.widget<ChannelCard>(_rowCards('Favoritos')).title, 'Gol TV');
    expect(find.text('Todos los canales'), findsOneWidget);
  });

  testWidgets('saved favourites and recent channels show as rows', (
    tester,
  ) async {
    await _pump(tester, stored: '{"favorites":[3],"recent":[1,2]}');

    expect(
      tester
          .widgetList<ChannelCard>(_rowCards('Favoritos'))
          .map((c) => c.title),
      ['Cine Clásico'],
    );
    expect(
      tester
          .widgetList<ChannelCard>(_rowCards('Vistos hace poco'))
          .map((c) => c.title),
      ['Canal 24', 'Gol TV'],
    );
  });

  testWidgets('rows hide while searching or filtering', (tester) async {
    await _pump(tester, stored: '{"favorites":[3],"recent":[1]}');

    await tester.enterText(find.byType(TextFormField), 'gol');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('channel-row-Favoritos')), findsNothing);
    expect(find.byType(PosterRow), findsNothing);
    expect(find.byType(ChannelCard), findsOneWidget);
  });

  testWidgets('copies of a channel share one card; long press picks one', (
    tester,
  ) async {
    _extra = [LiveChannel(id: 4, title: 'Gol TV HD 1080', categoryId: 2)];
    addTearDown(() => _extra = const []);
    await _pump(tester);

    final cards = tester.widgetList<ChannelCard>(find.byType(ChannelCard));
    expect(cards.map((c) => c.title), ['Canal 24', 'Gol TV', 'Cine Clásico']);
    expect(cards.elementAt(1).qualityLabel, 'Full HD');

    await tester.longPress(find.widgetWithText(ChannelCard, 'Gol TV'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('channel-quality-4')), findsOneWidget);
    expect(find.byKey(const Key('channel-quality-2')), findsOneWidget);
  });

  testWidgets('quality chip opens the copy picker', (tester) async {
    _extra = [LiveChannel(id: 4, title: 'Gol TV HD 1080', categoryId: 2)];
    addTearDown(() => _extra = const []);
    await _pump(tester);

    expect(find.byKey(const Key('quality-4')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('quality-4')),
        matching: find.text('Full HD'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('quality-4')),
        matching: find.byIcon(Icons.expand_more),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('quality-4')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('channel-quality-4')), findsOneWidget);
    expect(find.byKey(const Key('channel-quality-2')), findsOneWidget);
    // Bordered option cards, with a check on the chosen one.
    expect(
      find.descendant(
        of: find.byKey(const Key('channel-quality-4')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('channel-quality-2')),
        matching: find.byIcon(Icons.check),
      ),
      findsNothing,
    );
  });

  testWidgets('chip and selector follow the remembered copy', (tester) async {
    _extra = [LiveChannel(id: 4, title: 'Gol TV HD 1080', categoryId: 2)];
    addTearDown(() => _extra = const []);
    final confirmedAt = DateTime.now().millisecondsSinceEpoch;
    await _pump(
      tester,
      stored:
          '{"favorites":[],"recent":[],"rememberedCopies":'
          '[{"groupId":4,"copyId":2,"confirmedAtMs":$confirmedAt}]}',
    );

    // The remembered standard copy represents the group, not the
    // best Full HD one.
    expect(find.byKey(const Key('quality-2')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('quality-2')),
        matching: find.text('Estándar'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('quality-2')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('channel-quality-2')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('channel-quality-4')),
        matching: find.byIcon(Icons.check),
      ),
      findsNothing,
    );
  });

  testWidgets('recent row cards match the grid card size', (tester) async {
    await _pump(tester, stored: '{"favorites":[],"recent":[1,2]}');

    final recentSize = tester.getSize(_rowCards('Vistos hace poco').first);
    // Same cell as "Todos los canales": two columns on a 411 phone.
    expect(recentSize.width, closeTo((411 - 32 - 12) / 2, 0.01));
    expect(recentSize.height, closeTo(recentSize.width / 1.25, 0.01));
  });

  testWidgets('favourites and recent rows group copies of one channel', (
    tester,
  ) async {
    _extra = [LiveChannel(id: 4, title: 'Gol TV HD 1080', categoryId: 2)];
    addTearDown(() => _extra = const []);
    await _pump(tester, stored: '{"favorites":[2,4],"recent":[2,4,1]}');

    expect(_rowCards('Favoritos'), findsOneWidget);
    expect(
      tester.widget<ChannelCard>(_rowCards('Favoritos')).isFavorite,
      isTrue,
    );
    expect(
      tester
          .widgetList<ChannelCard>(_rowCards('Vistos hace poco'))
          .map((c) => c.title),
      ['Gol TV', 'Canal 24'],
    );

    await tester.tap(find.byKey(const Key('recent-remove-4')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<ChannelCard>(_rowCards('Vistos hace poco'))
          .map((c) => c.title),
      ['Canal 24'],
    );
    expect(_written, '{"favorites":[2,4],"recent":[1]}');
  });

  testWidgets('the X in the recent row removes and persists the channel', (
    tester,
  ) async {
    await _pump(tester, stored: '{"favorites":[1],"recent":[1,2]}');

    await tester.tap(find.byKey(const Key('recent-remove-1')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<ChannelCard>(_rowCards('Vistos hace poco'))
          .map((c) => c.title),
      ['Gol TV'],
    );
    expect(_written, '{"favorites":[1],"recent":[2]}');
    expect(find.text('Quitado de Vistos hace poco'), findsOneWidget);
  });

  testWidgets('undo restores the removed recent channel in place', (
    tester,
  ) async {
    await _pump(tester, stored: '{"favorites":[],"recent":[1,2]}');

    await tester.tap(find.byKey(const Key('recent-remove-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<ChannelCard>(_rowCards('Vistos hace poco'))
          .map((c) => c.title),
      ['Canal 24', 'Gol TV'],
    );
    expect(_written, '{"favorites":[],"recent":[1,2]}');
  });

  testWidgets('cards show the current programme from the guide', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.textContaining('Partido en directo'), findsOneWidget);
    expect(find.byKey(const Key('channel-programme-progress')), findsWidgets);
  });

  testWidgets('a failing guide leaves the grid working without lines', (
    tester,
  ) async {
    _guide = null;
    addTearDown(() => _guide = _defaultGuide());
    await _pump(tester);

    expect(find.byType(ChannelCard), findsWidgets);
    expect(find.textContaining('Partido en directo'), findsNothing);
  });

  testWidgets('a slow guide does not block the grid', (tester) async {
    _guideCalls = 0;
    _guideGate = Completer<EpgGuide>();
    addTearDown(() => _guideGate = null);
    tester.view.physicalSize = const Size(411, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogRepositoryProvider.overrideWithValue(_Repository()),
          channelPrefsRepositoryProvider.overrideWithValue(
            PrefsChannelPrefsRepository(
              reader: () => Future.syncValue(null),
              writer: (_) async {},
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: LiveScreen())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Channels are up while the guide is still downloading.
    expect(find.byType(ChannelCard), findsWidgets);
    expect(find.textContaining('Partido en directo'), findsNothing);
    expect(_guideCalls, 1);
  });

  testWidgets('a failed guide is retried and then shows', (tester) async {
    _guideFailures = 1;
    addTearDown(() => _guideFailures = 0);
    await _pump(tester);
    expect(find.textContaining('Partido en directo'), findsNothing);

    await tester.pump(const Duration(minutes: 5));
    await tester.pump();

    expect(_guideCalls, 2);
    expect(find.textContaining('Partido en directo'), findsOneWidget);
  });

  test('removing a recent channel keeps favourites and the rest', () {
    const prefs = ChannelPrefs(favorites: [1], recent: [1, 2, 3]);

    expect(prefs.withoutRecent(2).recent, [1, 3]);
    expect(prefs.withoutRecent(2).favorites, [1]);
    expect(prefs.withoutRecent(9).recent, [1, 2, 3]);
  });

  test('recent channels keep the latest first, without repeats, capped', () {
    var prefs = const ChannelPrefs();
    for (final id in [1, 2, 3, 1]) {
      prefs = prefs.withRecent(id);
    }
    expect(prefs.recent, [1, 3, 2]);
    for (var id = 10; id < 40; id++) {
      prefs = prefs.withRecent(id);
    }
    expect(prefs.recent.length, ChannelPrefs.maxRecent);
    expect(prefs.recent.first, 39);
  });
}
