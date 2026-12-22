import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/mobile_player_controls.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';

void main() {
  testWidgets('live controls put channels top right and hide track buttons '
      'without a choice', (tester) async {
    final labels = ValueNotifier(
      const EpisodeLabels(current: 'Nova Deportes 1'),
    );
    final choices = ValueNotifier<TrackChoices>((
      audio: false,
      subtitles: false,
    ));
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);
    final calls = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: MobilePlayerControls(
          labels: labels,
          isLive: true,
          canZap: true,
          choices: choices,
          onBack: () => calls.add('back'),
          onChannels: () => calls.add('channels'),
          onPreviousChannel: () => calls.add('previous'),
          onNextChannel: () => calls.add('next'),
          onSubtitles: () => calls.add('subtitles'),
          onAudio: () => calls.add('audio'),
          onToggleFit: () => calls.add('fit'),
          child: Builder(
            builder: (context) {
              final theme = MaterialVideoControlsTheme.of(context).normal;
              return Scaffold(
                body: Column(
                  children: [
                    Row(children: theme.topButtonBar),
                    Row(children: theme.bottomButtonBar),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.byTooltip('Canales'), findsOneWidget);
    expect(find.text('Nova Deportes 1'), findsOneWidget);
    expect(find.text('EN DIRECTO'), findsOneWidget);
    expect(find.byIcon(Icons.subtitles_outlined), findsNothing);
    expect(find.byIcon(Icons.audiotrack_outlined), findsNothing);

    await tester.tap(find.byTooltip('Canales'));
    expect(calls, ['channels']);

    choices.value = (audio: true, subtitles: true);
    await tester.pump();
    expect(find.byIcon(Icons.subtitles_outlined), findsOneWidget);
    expect(find.byIcon(Icons.audiotrack_outlined), findsOneWidget);
  });
}
