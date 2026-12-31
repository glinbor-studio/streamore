import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';

import '../features/catalog/reminder_fakes.dart';

class _MemoryRepository implements ProgrammeReminderRepository {
  List<ProgrammeReminder> saved = [];

  @override
  Future<List<ProgrammeReminder>> load() async => saved;

  @override
  Future<void> save(List<ProgrammeReminder> reminders) async =>
      saved = reminders;
}

PlaybackTarget _copy(int id) => PlaybackTarget(
  kind: PlaybackKind.live,
  id: id,
  title: 'Nova Deportes 1',
  url: 'demo',
);

void main() {
  // Far ahead, so the real clock never reaches these programmes.
  final now = DateTime(2090, 1, 14, 20, 30);
  EpgProgramme programme(String title, int start) => EpgProgramme(
    channelId: 'nova.es',
    title: title,
    start: DateTime(2090, 1, 14, start),
    end: DateTime(2090, 1, 14, start + 1),
  );
  final schedule = [
    programme('Partido en directo', 20),
    programme('Resumen del partido', 21),
    programme('Rueda de prensa', 22),
  ];

  late _MemoryRepository repository;
  setUp(() => repository = _MemoryRepository());

  Future<void> openGuide(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hiddenLiveCategoriesAccountKeyProvider.overrideWith((ref) => 'a'),
          programmeReminderRepositoryProvider.overrideWithValue(repository),
          programmeReminderAlarmsProvider.overrideWithValue(FakeAlarms()),
          ...playerReminderOverrides,
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showEpgGuide(
                  context,
                  channelTitle: 'Nova Deportes 1',
                  schedule: schedule,
                  now: now,
                  channel: PlaybackTarget(
                    kind: PlaybackKind.live,
                    id: 7,
                    title: 'Nova Deportes 1',
                    url: 'demo',
                    sourceCopiesBuilder: () => [_copy(7), _copy(8)],
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('picking a future programme adds its reminder, and again '
      'removes it', (tester) async {
    await openGuide(tester);
    expect(find.byIcon(Icons.notifications_outlined), findsNWidgets(2));

    await tester.tap(find.text('Resumen del partido'));
    await tester.pumpAndSettle();

    expect(repository.saved.single.title, 'Resumen del partido');
    expect(repository.saved.single.channelId, 7);
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    expect(
      find.textContaining('Te avisaremos a las 20:55 y al empezar'),
      findsOneWidget,
    );

    await tester.tap(find.text('Resumen del partido'));
    await tester.pumpAndSettle();

    expect(repository.saved, isEmpty);
    expect(find.byIcon(Icons.notifications_active), findsNothing);
    expect(find.textContaining('Te avisaremos'), findsNothing);
  });

  testWidgets('a reminder set on another copy of the channel shows here', (
    tester,
  ) async {
    repository.saved = [
      ProgrammeReminder.forProgramme(
        accountKey: 'a',
        channelId: 8,
        channelTitle: 'Nova Deportes 1',
        epgChannelId: 'nova.es',
        programme: schedule[2],
        now: now,
      ),
    ];
    await openGuide(tester);

    expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    expect(find.textContaining('Te avisaremos a las 21:55'), findsOneWidget);
  });

  testWidgets('picking the programme on air goes back to the video', (
    tester,
  ) async {
    await openGuide(tester);

    await tester.tap(find.text('Partido en directo'));
    await tester.pumpAndSettle();

    expect(find.byType(EpgGuidePanel), findsNothing);
    expect(repository.saved, isEmpty);
  });
}
