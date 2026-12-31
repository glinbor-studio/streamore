import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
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
    final guide = ValueNotifier<LiveGuideState?>((
      current: EpgProgramme(
        channelId: 'nova.es',
        title: 'Partido en directo',
        start: DateTime(2026, 12, 22, 20),
        end: DateTime(2026, 12, 22, 21),
      ),
      now: DateTime(2026, 12, 22, 20, 30),
    ));
    addTearDown(guide.dispose);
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
          guide: guide,
          onGuide: () => calls.add('guide'),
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
    expect(find.byTooltip('Guía'), findsOneWidget);
    expect(
      find.text('Ahora: Partido en directo · hasta 21:00'),
      findsOneWidget,
    );
    expect(find.text('Nova Deportes 1'), findsOneWidget);
    expect(find.text('EN DIRECTO'), findsOneWidget);
    expect(find.byIcon(Icons.subtitles_outlined), findsNothing);
    expect(find.byIcon(Icons.audiotrack_outlined), findsNothing);

    await tester.tap(find.byTooltip('Guía'));
    await tester.tap(find.byTooltip('Canales'));
    expect(calls, ['guide', 'channels']);

    // Zapping swaps the line through the notifier, like the title.
    guide.value = null;
    await tester.pump();
    expect(find.textContaining('Ahora:'), findsNothing);
    expect(find.text('EN DIRECTO'), findsOneWidget);

    choices.value = (audio: true, subtitles: true);
    await tester.pump();
    expect(find.byIcon(Icons.subtitles_outlined), findsOneWidget);
    expect(find.byIcon(Icons.audiotrack_outlined), findsOneWidget);
  });

  testWidgets('an episode arrow only shows when there is such an episode', (
    tester,
  ) async {
    // Without numbers: the test font makes them wider than the button.
    final labels = ValueNotifier(const EpisodeLabels(hasNext: true));
    final choices = ValueNotifier<TrackChoices>((
      audio: false,
      subtitles: false,
    ));
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);
    final calls = <String>[];
    const play = Key('play');

    await tester.pumpWidget(
      MaterialApp(
        home: MobilePlayerControls(
          labels: labels,
          isLive: false,
          canZap: false,
          choices: choices,
          onBack: () {},
          onChannels: () {},
          onPreviousChannel: () => calls.add('previous'),
          onNextChannel: () => calls.add('next'),
          onSubtitles: () {},
          onAudio: () {},
          onToggleFit: () {},
          child: Builder(
            builder: (context) => Scaffold(
              body: Row(
                children: [
                  for (final w in MaterialVideoControlsTheme.of(
                    context,
                  ).normal.primaryButtonBar)
                    // media_kit's own button needs a VideoState above it.
                    if (w is MaterialPlayOrPauseButton)
                      const SizedBox.square(key: play, dimension: 56)
                    else
                      w,
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final previous = find.byTooltip('Episodio anterior').hitTestable();
    final next = find.byTooltip('Episodio siguiente').hitTestable();

    expect(previous, findsNothing);
    await tester.tap(next);
    final centre = tester.getCenter(find.byKey(play));

    labels.value = const EpisodeLabels(hasPrevious: true);
    await tester.pump();
    expect(next, findsNothing);
    await tester.tap(previous);
    expect(calls, ['next', 'previous']);
    // The empty side keeps its space, so play stays in the middle.
    expect(tester.getCenter(find.byKey(play)), centre);
  });
}
