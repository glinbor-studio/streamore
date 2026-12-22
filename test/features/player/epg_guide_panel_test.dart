import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';

void main() {
  final now = DateTime(2026, 12, 22, 20, 30);
  EpgProgramme programme(String title, int start, int end, {String? desc}) =>
      EpgProgramme(
        channelId: 'nova.es',
        title: title,
        start: DateTime(2026, 12, 22, start),
        end: DateTime(2026, 12, 22, end),
        description: desc,
      );

  final schedule = [
    programme('Partido en directo', 20, 21, desc: 'La previa y el partido.'),
    programme('Resumen del partido', 21, 22),
    programme('Rueda de prensa', 22, 23),
  ];

  testWidgets('the guide panel checks now and lists next and upcoming', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpgGuidePanel(
            channelTitle: 'Nova Deportes 1',
            schedule: schedule,
            now: now,
          ),
        ),
      ),
    );

    expect(find.text('Guía · Nova Deportes 1'), findsOneWidget);
    expect(find.text('Partido en directo'), findsOneWidget);
    expect(find.textContaining('Ahora · 20:00–21:00'), findsOneWidget);
    expect(find.textContaining('La previa y el partido.'), findsOneWidget);
    expect(find.text('Resumen del partido'), findsOneWidget);
    expect(find.text('Después · 21:00–22:00'), findsOneWidget);
    expect(find.text('Rueda de prensa'), findsOneWidget);
    expect(find.text('22:00–23:00'), findsOneWidget);
    // Only the current programme is checked, with its progress.
    expect(find.byIcon(Icons.check), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('epg-guide-progress')),
    );
    expect(progress.value, 0.5);
  });

  testWidgets('the guide panel says so when there is no guide', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpgGuidePanel(
            channelTitle: 'Nova Deportes 1',
            schedule: const [],
            now: now,
          ),
        ),
      ),
    );

    expect(find.text('Sin guía para este canal'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('channel rows show the current programme', (tester) async {
    const channels = [
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 1,
        title: 'Nova Deportes 1',
        subtitle: 'Full HD',
        url: 'demo',
      ),
      PlaybackTarget(
        kind: PlaybackKind.live,
        id: 2,
        title: 'Aurora Noticias 24',
        subtitle: 'HD',
        url: 'demo',
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChannelListPanel(
            channels: channels,
            currentId: 1,
            programmes: {1: schedule.first},
            onPick: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('20:00–21:00 · Partido en directo'), findsOneWidget);
    expect(find.text('Full HD'), findsOneWidget);
    expect(find.text('HD'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
