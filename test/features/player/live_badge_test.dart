import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/shared/theme/app_theme.dart';

void main() {
  testWidgets('says EN DIRECTO next to a dot in the live color', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: LiveBadge())),
      ),
    );

    expect(find.text('EN DIRECTO'), findsOneWidget);
    final dot = tester.widget<DecoratedBox>(
      find.byKey(const Key('live-badge-dot')),
    );
    expect((dot.decoration as BoxDecoration).color, AppColors.live);
  });

  testWidgets('the now line shows Ahora, the end and the progress', (
    tester,
  ) async {
    final programme = EpgProgramme(
      channelId: 'nova.es',
      title: 'Partido en directo',
      start: DateTime(2026, 12, 22, 20),
      end: DateTime(2026, 12, 22, 21),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: LiveNowLine(
              programme: programme,
              now: DateTime(2026, 12, 22, 20, 30),
            ),
          ),
        ),
      ),
    );

    expect(
      find.text('Ahora: Partido en directo · hasta 21:00'),
      findsOneWidget,
    );
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('live-now-progress')),
    );
    expect(progress.value, 0.5);
  });

  testWidgets('the progress bar drops when there is no room for it', (
    tester,
  ) async {
    final programme = EpgProgramme(
      channelId: 'nova.es',
      title: 'Partido en directo',
      start: DateTime(2026, 12, 22, 20),
      end: DateTime(2026, 12, 22, 21),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 120,
            child: LiveNowLine(
              programme: programme,
              now: DateTime(2026, 12, 22, 20, 30),
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('live-now-progress')), findsNothing);
  });
}
