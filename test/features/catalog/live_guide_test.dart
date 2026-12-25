import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/live_screen.dart';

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
  ];

  @override
  Future<List<LiveChannel>> liveChannels() async => [
    LiveChannel(id: 1, title: 'Canal 24', categoryId: 1, epgChannelId: 'c24'),
    LiveChannel(id: 2, title: 'Gol TV', categoryId: 2, epgChannelId: 'gol'),
    for (var i = 3; i <= 30; i++)
      LiveChannel(id: i, title: 'Canal $i', categoryId: 1),
  ];

  @override
  Future<EpgGuide> liveGuide() async {
    final now = DateTime.now();
    EpgProgramme programme(String id, String title, int from, int to) =>
        EpgProgramme(
          channelId: id,
          title: title,
          start: now.add(Duration(hours: from)),
          end: now.add(Duration(hours: to)),
          description: 'Descripción de $title.',
        );
    return EpgGuide({
      'c24': [
        programme('c24', 'Boletín en directo', -1, 1),
        programme('c24', 'El tiempo', 1, 2),
      ],
      'gol': [
        programme('gol', 'Partido en directo', -1, 1),
        programme('gol', 'Resumen de la jornada', 1, 2),
      ],
    });
  }
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(411, 900);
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
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the selector swaps channels for the guide and back', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('live-view-channels')), findsOneWidget);
    expect(find.byKey(const Key('epg-guide-grid')), findsNothing);

    await tester.tap(find.byKey(const Key('live-view-guide')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('epg-guide-grid')), findsOneWidget);
    expect(find.text('Partido en directo'), findsWidgets);
    expect(find.text('Boletín en directo'), findsWidgets);

    await tester.tap(find.byKey(const Key('live-view-channels')));
    await tester.pumpAndSettle();
    expect(find.text('Todos los canales'), findsOneWidget);
  });

  testWidgets('the guide respects the search and keeps it on return', (
    tester,
  ) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextFormField).first, 'gol');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('live-view-guide')));
    await tester.pumpAndSettle();

    expect(find.text('Partido en directo'), findsWidgets);
    expect(find.text('Boletín en directo'), findsNothing);

    await tester.tap(find.byKey(const Key('live-view-channels')));
    await tester.pumpAndSettle();
    expect(find.text('gol'), findsOneWidget);
    expect(find.text('Gol TV'), findsWidgets);
  });

  testWidgets('switching views keeps the channel grid position', (
    tester,
  ) async {
    await _pump(tester);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    final before = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;
    expect(before, greaterThan(0));

    await tester.tap(find.byKey(const Key('live-view-guide')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('live-view-channels')));
    await tester.pumpAndSettle();

    final after = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;
    expect(after, before);
  });
}
