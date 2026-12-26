import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/programme_reminder_host.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/prefs_channel_prefs_repository.dart';
import 'package:streamora/features/catalog/data/prefs_programme_reminder_repository.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/features/player/domain/playback.dart';

import '../features/catalog/reminder_fakes.dart';

class _Repository extends DemoCatalogRepository {
  new() : super(() async => '{}');

  @override
  Future<List<LiveChannel>> liveChannels() async => [
    LiveChannel(id: 1, title: 'Canal 24'),
    LiveChannel(id: 7, title: 'Gol TV'),
  ];

  @override
  Uri liveUrl(LiveChannel channel) =>
      Uri.parse('https://example.com/${channel.id}.m3u8');
}

Future<ProviderContainer> _pump(WidgetTester tester, FakeAlarms alarms) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const ProgrammeReminderHost(child: Scaffold(body: Text('Inicio'))),
      ),
      GoRoute(
        path: '/player',
        builder: (_, state) => Scaffold(
          body: Text('Viendo ${(state.extra! as PlaybackTarget).title}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        hiddenLiveCategoriesAccountKeyProvider.overrideWithValue('a'),
        catalogRepositoryProvider.overrideWithValue(_Repository()),
        programmeReminderAlarmsProvider.overrideWithValue(alarms),
        programmeReminderRepositoryProvider.overrideWithValue(
          PrefsProgrammeReminderRepository(
            reader: () async => null,
            writer: (_) async {},
          ),
        ),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () async => null,
            writer: (_) async {},
          ),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  // The home stays under the player when a notification opened the app.
  return ProviderScope.containerOf(
    tester.element(find.text('Inicio', skipOffstage: false)),
  );
}

void main() {
  testWidgets('a due reminder shows a notice that opens the channel', (
    tester,
  ) async {
    final container = await _pump(tester, FakeAlarms());
    final now = DateTime.now();
    // Already under way: due at once, without waiting on a real clock.
    await container
        .read(programmeRemindersProvider.notifier)
        .add(
          LiveChannel(id: 7, title: 'Gol TV'),
          EpgProgramme(
            channelId: 'gol.es',
            title: 'Partido',
            start: now.subtract(const Duration(minutes: 1)),
            end: now.add(const Duration(hours: 1)),
          ),
        );
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pumpAndSettle();

    expect(find.text('Partido'), findsOneWidget);
    expect(find.text('Ya ha empezado · Gol TV'), findsOneWidget);
    expect(container.read(programmeRemindersProvider).value, isEmpty);

    await tester.tap(find.text('Ver canal'));
    await tester.pumpAndSettle();
    expect(find.text('Viendo Gol TV'), findsOneWidget);
  });

  testWidgets('a tapped notification opens its channel, not other accounts', (
    tester,
  ) async {
    final alarms = FakeAlarms();
    await _pump(tester, alarms);

    alarms.onOpened!('b|7|0');
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);

    alarms.onOpened!('a|7|0');
    await tester.pumpAndSettle();
    expect(find.text('Viendo Gol TV'), findsOneWidget);
  });

  testWidgets('the notification that started the app opens its channel', (
    tester,
  ) async {
    await _pump(tester, FakeAlarms()..opened = 'a|7|0');
    expect(find.text('Viendo Gol TV'), findsOneWidget);
  });

  testWidgets('a channel that is gone says so', (tester) async {
    final alarms = FakeAlarms();
    await _pump(tester, alarms);
    alarms.onOpened!('a|99|0');
    await tester.pumpAndSettle();
    expect(find.text('No se pudo abrir el canal.'), findsOneWidget);
  });
}
