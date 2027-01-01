import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

DesktopShortcutActions _actions({
  VoidCallback? previousEpisode,
  VoidCallback? nextEpisode,
}) => DesktopShortcutActions(
  play: () {},
  pause: () {},
  playOrPause: () {},
  seek: (_) {},
  volume: (_) {},
  toggleFullscreen: () {},
  exitFullscreen: () {},
  isFullscreen: () => false,
  close: () {},
  previousEpisode: previousEpisode,
  nextEpisode: nextEpisode,
);

/// The button inside a halo, or [w] itself.
Widget _unhaloed(Widget w) =>
    w is DecoratedBox && w.decoration is BoxDecoration ? w.child! : w;

bool _isHalo(Widget w) =>
    w is DecoratedBox &&
    (w.decoration as BoxDecoration?)?.gradient is RadialGradient;

void main() {
  late ValueNotifier<EpisodeLabels> labels;
  late List<String> calls;

  setUp(() {
    labels = ValueNotifier(const EpisodeLabels(current: 'Ep. 2: Piloto'));
    calls = [];
  });

  tearDown(() => labels.dispose());

  MaterialDesktopVideoControlsThemeData theme({
    Widget? download,
    bool isLive = false,
    ValueListenable<TrackChoices>? choices,
    VoidCallback? onChannels,
    ValueListenable<LiveGuideState?>? guide,
    VoidCallback? onGuide,
  }) => desktopControlsTheme(
    actions: _actions(
      previousEpisode: () => calls.add('previous'),
      nextEpisode: () => calls.add('next'),
    ),
    isLive: isLive,
    labels: labels,
    onBack: () => calls.add('back'),
    onSubtitles: () => calls.add('subtitles'),
    onAudio: () => calls.add('audio'),
    onToggleFit: () => calls.add('fit'),
    download: download,
    choices: choices,
    onChannels: onChannels,
    guide: guide,
    onGuide: onGuide,
  );

  Future<void> pumpBar(WidgetTester tester, List<Widget> bar) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Row(children: bar)),
        ),
      );

  testWidgets('the top bar has the back arrow and the title, as on Android', (
    tester,
  ) async {
    await pumpBar(tester, theme().topButtonBar);

    expect(find.byKey(const Key('player-back')), findsOneWidget);
    expect(find.text('Ep. 2: Piloto'), findsOneWidget);

    await tester.tap(find.byKey(const Key('player-back')));
    expect(calls, ['back']);
  });

  testWidgets('the title follows the episode that is playing', (tester) async {
    await pumpBar(tester, theme().topButtonBar);

    labels.value = const EpisodeLabels(current: 'Ep. 3: Siguiente');
    await tester.pump();

    expect(find.text('Ep. 3: Siguiente'), findsOneWidget);
    expect(find.text('Ep. 2: Piloto'), findsNothing);
  });

  test('without track choices the bottom bar only carries image fit', () {
    final keys = theme().bottomButtonBar.map((w) => w.key).toList();

    expect(keys, isNot(contains(const Key('player-subtitles'))));
    expect(keys, isNot(contains(const Key('player-audio'))));
    expect(keys, contains(const Key('player-fit')));
  });

  test('the bottom bar has a download slot only when one is given', () {
    final without = theme().bottomButtonBar.map((w) => w.key);
    expect(without, isNot(contains(const Key('player-download'))));

    final withSlot = theme(
      download: const SizedBox(key: Key('player-download')),
    ).bottomButtonBar.map((w) => w.key);
    expect(withSlot, contains(const Key('player-download')));
  });

  testWidgets('an episode arrow only shows when there is such an episode', (
    tester,
  ) async {
    final previous = find.byKey(const Key('player-previous-episode'));
    final next = find.byKey(const Key('player-next-episode'));
    // Only our own buttons: media_kit's need a VideoState above them.
    await pumpBar(tester, [
      for (final w in theme().bottomButtonBar)
        if (w is ValueListenableBuilder<EpisodeLabels>) w,
    ]);
    expect(previous, findsNothing);
    expect(next, findsNothing);

    labels.value = const EpisodeLabels(next: '2');
    await tester.pump();
    expect(previous, findsNothing);
    await tester.tap(next);

    labels.value = const EpisodeLabels(previous: '1');
    await tester.pump();
    expect(next, findsNothing);
    await tester.tap(previous);
    expect(calls, ['next', 'previous']);
  });

  testWidgets('the loading spinner is white, like the buttons', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Builder(builder: theme().bufferingIndicatorBuilder!)),
    );
    final spinner = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(spinner.color, Colors.white);
  });

  test('a movie shows the seek bar and the position', () {
    final data = theme();

    expect(data.displaySeekBar, isTrue);
    expect(
      data.bottomButtonBar.whereType<MaterialDesktopPositionIndicator>(),
      isNotEmpty,
    );
    expect(data.bottomButtonBar.whereType<LiveBadge>(), isEmpty);
  });

  test('live TV swaps the seek bar and the time for the EN DIRECTO badge', () {
    final data = theme(isLive: true);

    expect(data.displaySeekBar, isFalse);
    expect(
      data.bottomButtonBar.whereType<MaterialDesktopPositionIndicator>(),
      isEmpty,
    );
    expect(data.bottomButtonBar.whereType<LiveBadge>(), hasLength(1));
  });

  testWidgets('the channel list sits top right, apart from playback', (
    tester,
  ) async {
    final data = theme(onChannels: () => calls.add('channels'));
    await pumpBar(tester, data.topButtonBar);

    expect(find.byKey(const Key('player-channels')), findsOneWidget);
    expect(
      data.bottomButtonBar.map((w) => w.key),
      isNot(contains(const Key('player-channels'))),
    );
    await tester.tap(find.byKey(const Key('player-channels')));
    expect(calls, ['channels']);
  });

  testWidgets('track buttons hide without a choice and show with one', (
    tester,
  ) async {
    final choices = ValueNotifier<TrackChoices>((
      audio: false,
      subtitles: false,
    ));
    addTearDown(choices.dispose);
    // Only our own buttons: media_kit's need a VideoState above them.
    await pumpBar(tester, [
      for (final w in theme(choices: choices).bottomButtonBar)
        if (w is ValueListenableBuilder<TrackChoices> ||
            w.key == const Key('player-fit'))
          w,
    ]);

    expect(find.byKey(const Key('player-subtitles')), findsNothing);
    expect(find.byKey(const Key('player-audio')), findsNothing);
    expect(find.byKey(const Key('player-fit')), findsOneWidget);

    choices.value = (audio: true, subtitles: true);
    await tester.pump();

    expect(find.byKey(const Key('player-subtitles')), findsOneWidget);
    expect(find.byKey(const Key('player-audio')), findsOneWidget);
  });

  testWidgets('the bottom buttons call their actions', (tester) async {
    final choices = ValueNotifier<TrackChoices>((audio: true, subtitles: true));
    addTearDown(choices.dispose);
    final bar = [
      for (final w in theme(choices: choices).bottomButtonBar)
        if (w is ValueListenableBuilder<TrackChoices> ||
            w.key == const Key('player-fit'))
          w,
    ];
    await pumpBar(tester, bar);

    for (final key in ['player-subtitles', 'player-audio', 'player-fit']) {
      await tester.tap(find.byKey(Key(key)));
    }
    expect(calls, ['subtitles', 'audio', 'fit']);
  });

  testWidgets('live desktop controls carry the guide button and now line', (
    tester,
  ) async {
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
    final data = theme(
      isLive: true,
      onChannels: () => calls.add('channels'),
      guide: guide,
      onGuide: () => calls.add('guide'),
    );

    await pumpBar(tester, data.topButtonBar);
    expect(find.byKey(const Key('player-guide')), findsOneWidget);
    expect(find.byKey(const Key('player-channels')), findsOneWidget);
    await tester.tap(find.byKey(const Key('player-guide')));
    expect(calls, ['guide']);

    // Only our own bottom widgets: media_kit's need a VideoState.
    await pumpBar(tester, [
      for (final w in data.bottomButtonBar)
        if (w is LiveBadge || w is Flexible || w is Spacer) w,
    ]);
    expect(find.text('EN DIRECTO'), findsOneWidget);
    expect(
      find.text('Ahora: Partido en directo · hasta 21:00'),
      findsOneWidget,
    );
  });

  for (final programme in [true, false]) {
    testWidgets('live buttons stay at the right edge '
        '${programme ? 'with' : 'without'} a programme', (tester) async {
      final guide = ValueNotifier<LiveGuideState?>(
        programme
            ? (
                current: EpgProgramme(
                  channelId: 'nova.es',
                  title: 'Partido',
                  start: DateTime(2026, 12, 22, 20),
                  end: DateTime(2026, 12, 22, 21),
                ),
                now: DateTime(2026, 12, 22, 20, 30),
              )
            : null,
      );
      addTearDown(guide.dispose);
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = theme(isLive: true, guide: guide, onGuide: () {});

      // Our own widgets only: media_kit's need a VideoState.
      await pumpBar(tester, [
        for (final w in data.bottomButtonBar)
          if (w is LiveBadge ||
              w is Flexible ||
              w is Spacer ||
              w.key == const Key('player-fit'))
            w,
      ]);

      final right = tester.getTopRight(find.byKey(const Key('player-fit')));
      expect(right.dx, 1280);
    });
  }

  testWidgets('every button shows the focus ring for the keyboard', (
    tester,
  ) async {
    // media_kit turns its focus colour off, so a Tab walk was invisible.
    final choices = ValueNotifier<TrackChoices>((audio: true, subtitles: true));
    addTearDown(choices.dispose);
    final data = theme(choices: choices, onChannels: () {}, onGuide: () {});

    await pumpBar(tester, data.topButtonBar);
    for (final key in ['player-back', 'player-guide', 'player-channels']) {
      final button = find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(IconButton),
        matchRoot: true,
      );
      expect(
        find.ancestor(of: button, matching: find.byType(FocusRing)),
        findsOneWidget,
        reason: key,
      );
    }

    // media_kit's own focusable buttons come wrapped too.
    final wrapped = [
      for (final w in data.bottomButtonBar.whereType<FocusRing>())
        _unhaloed(w.child).runtimeType,
    ];
    expect(
      wrapped,
      containsAll(<Type>[
        MaterialDesktopPlayOrPauseButton,
        MaterialDesktopVolumeButton,
        MaterialDesktopFullscreenButton,
      ]),
    );
  });

  testWidgets('every button has a dark halo, to read over a light video', (
    tester,
  ) async {
    final choices = ValueNotifier<TrackChoices>((audio: true, subtitles: true));
    addTearDown(choices.dispose);
    final data = theme(choices: choices, onChannels: () {}, onGuide: () {});

    await pumpBar(tester, data.topButtonBar);
    for (final key in ['player-back', 'player-guide', 'player-channels']) {
      expect(
        find.ancestor(
          of: find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(IconButton),
          ),
          matching: find.byWidgetPredicate(_isHalo),
        ),
        findsOneWidget,
        reason: key,
      );
    }
    for (final ring in data.bottomButtonBar.whereType<FocusRing>()) {
      expect(_isHalo(ring.child), isTrue, reason: '${ring.child}');
    }
  });

  testWidgets('text over the video carries a shadow', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ReadableOverVideo(child: Text('12:00 / 45:00'))),
    );

    final style = DefaultTextStyle.of(
      tester.element(find.text('12:00 / 45:00')),
    ).style;
    expect(style.shadows, isNotEmpty);
  });
}
