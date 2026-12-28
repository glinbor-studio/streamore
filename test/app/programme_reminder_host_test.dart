import 'dart:convert';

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
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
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
    LiveChannel(id: 7, title: 'Gol TV HD'),
    LiveChannel(id: 8, title: 'Gol TV'),
  ];

  @override
  String liveUrl(LiveChannel channel) =>
      'https://example.com/${channel.id}.m3u8';
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  FakeAlarms alarms, {
  String? channelPrefsJson,
  Duration channelPrefsDelay = Duration.zero,
  String? remindersJson,
  VoidCallback? onFrame,
}) async {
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
          body: Text(
            'Viendo ${(state.extra! as PlaybackTarget).title} '
            '(${(state.extra! as PlaybackTarget).id})',
          ),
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
            reader: () async => remindersJson,
            writer: (_) async {},
          ),
        ),
        channelPrefsRepositoryProvider.overrideWithValue(
          PrefsChannelPrefsRepository(
            reader: () async {
              await Future<void>.delayed(channelPrefsDelay);
              return channelPrefsJson;
            },
            writer: (_) async {},
          ),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  if (onFrame != null) {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      onFrame();
    }
  }
  await tester.pumpAndSettle();
  // The home loads under the player when a notification opened the app.
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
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
    expect(find.text('Viendo Gol TV (7)'), findsOneWidget);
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
    expect(find.text('Viendo Gol TV (7)'), findsOneWidget);
  });

  testWidgets('the notification that started the app opens its channel', (
    tester,
  ) async {
    await _pump(tester, FakeAlarms()..opened = 'a|7|0');
    expect(find.text('Viendo Gol TV (7)'), findsOneWidget);
  });

  testWidgets('a channel that is gone says so', (tester) async {
    final alarms = FakeAlarms();
    await _pump(tester, alarms);
    alarms.onOpened!('a|99|0');
    await tester.pumpAndSettle();
    expect(find.text('No se pudo abrir el canal.'), findsOneWidget);
  });

  testWidgets('a cold start plays the remembered copy, like Live does', (
    tester,
  ) async {
    final prefs = jsonEncode({
      'favorites': <int>[],
      'recent': <int>[],
      'rememberedCopies': [
        {
          'groupId': 7,
          'copyId': 8,
          'confirmedAtMs': DateTime.now().millisecondsSinceEpoch,
        },
      ],
    });
    await _pump(
      tester,
      FakeAlarms()..opened = 'a|7|0',
      channelPrefsJson: prefs,
      // Preferences land after the channels on a cold start; the
      // opening must wait for them instead of playing the stored
      // copy blind.
      channelPrefsDelay: const Duration(milliseconds: 50),
    );
    expect(find.text('Viendo Gol TV (8)'), findsOneWidget);
  });

  testWidgets('a cold start waits on a clean screen, not on the home', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeAlarms()..opened = 'a|7|0',
      channelPrefsDelay: const Duration(milliseconds: 300),
      onFrame: () {
        expect(find.text('Inicio', skipOffstage: false), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      },
    );
    expect(find.text('Viendo Gol TV (7)'), findsOneWidget);
  });

  testWidgets('a cold start that cannot open the channel shows the home', (
    tester,
  ) async {
    await _pump(tester, FakeAlarms()..opened = 'a|99|0');
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('No se pudo abrir el canal.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the same notification delivered twice opens one player', (
    tester,
  ) async {
    final alarms = FakeAlarms();
    await _pump(tester, alarms);

    // Cold start can deliver the tap through both the opened event
    // and takeOpened; two players would fight for the one stream
    // connection the account allows.
    alarms.onOpened!('a|7|0');
    alarms.onOpened!('a|7|0');
    await tester.pumpAndSettle();

    expect(find.text('Viendo Gol TV (7)', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a cold start does not also announce the opened reminder', (
    tester,
  ) async {
    final now = DateTime.now();
    final reminder = ProgrammeReminder(
      accountKey: 'a',
      channelId: 7,
      channelTitle: 'Gol TV',
      title: 'Partido',
      start: now.subtract(const Duration(minutes: 1)),
      end: now.add(const Duration(hours: 1)),
      notifyAt: now.subtract(const Duration(minutes: 11)),
    );
    await _pump(
      tester,
      FakeAlarms()..opened = reminder.id,
      remindersJson: jsonEncode([reminder.toJson()]),
    );

    expect(find.text('Viendo Gol TV (7)'), findsOneWidget);
    expect(find.text('Ver canal'), findsNothing);
    expect(find.text('Partido'), findsNothing);
  });
}
