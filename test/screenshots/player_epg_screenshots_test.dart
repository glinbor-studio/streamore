// Renders the live player EPG with demo data and no live player: the
// «Ahora» line with progress next to EN DIRECTO, the guide panel the
// info button opens and the channel rows with their current
// programme. Fixed clock times, so the shots never drift.
//
// Separate file on purpose: the screenshots action copies the PR tests
// onto the base to render the "before" side, and these widgets do not
// exist there yet, so this file fails to load on the base and its
// screens publish as new while the rest still render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/epg_guide_panel.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/mobile_player_controls.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

import 'screenshot_harness.dart';

final _now = DateTime(2026, 12, 22, 20, 30);

EpgProgramme _programme(String title, int start, int end, {String? desc}) =>
    EpgProgramme(
      channelId: 'demo',
      title: title,
      start: DateTime(2026, 12, 22, start),
      end: DateTime(2026, 12, 22, end),
      description: desc,
    );

final List<EpgProgramme> _schedule = [
  _programme(
    'Partido en directo',
    20,
    21,
    desc: 'La previa, el partido y el análisis del descanso.',
  ),
  _programme('Resumen del partido', 21, 22, desc: 'Los goles y las jugadas.'),
  _programme('Rueda de prensa', 22, 23),
  _programme('Previa del próximo partido', 23, 24),
];

const _channels = [
  PlaybackTarget(
    kind: PlaybackKind.live,
    id: 104,
    title: 'Nova Deportes 1',
    subtitle: 'Full HD',
    url: 'demo',
  ),
  PlaybackTarget(
    kind: PlaybackKind.live,
    id: 105,
    title: 'Nova Deportes 2',
    subtitle: 'Full HD',
    url: 'demo',
  ),
  PlaybackTarget(
    kind: PlaybackKind.live,
    id: 106,
    title: 'Fútbol Arena',
    subtitle: 'HD',
    url: 'demo',
  ),
  PlaybackTarget(
    kind: PlaybackKind.live,
    id: 100,
    title: 'Aurora Noticias 24',
    subtitle: 'Full HD',
    url: 'demo',
  ),
  PlaybackTarget(
    kind: PlaybackKind.live,
    id: 108,
    title: 'Clásicos del cine',
    subtitle: 'HD',
    url: 'demo',
  ),
  PlaybackTarget(
    kind: PlaybackKind.live,
    id: 112,
    title: 'TV infantil',
    subtitle: 'HD',
    url: 'demo',
  ),
];

final Map<int, EpgProgramme> _programmes = {
  104: _schedule.first,
  105: _programme('Tenis en directo', 20, 22),
  106: _programme('Previa del derbi', 20, 21),
  100: _programme('Boletín en directo', 20, 21),
  108: _programme('Cine en directo', 19, 21),
  112: _programme('Dibujos en directo', 20, 21),
};

ValueNotifier<LiveGuideState?> _guide() =>
    ValueNotifier((current: _schedule.first, now: _now));

/// The mobile live controls with the EPG line, then the guide panel
/// and the channel list it sits next to. media_kit's play/pause
/// button needs a live player, so the primary bar keeps the real
/// zapping buttons and a static pause icon in its place.
void _androidEpgSuite() {
  testScreenshots('android live player EPG, guide panel and channel list', (
    tester,
  ) async {
    await loadScreenshotFonts(tester);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view
      ..physicalSize = const Size(892, 412) * 2.625
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final labels = ValueNotifier(
      const EpisodeLabels(current: 'Nova Deportes 1'),
    );
    final choices = ValueNotifier<TrackChoices>((
      audio: false,
      subtitles: false,
    ));
    final guide = _guide();
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);
    addTearDown(guide.dispose);

    await tester.pumpWidget(
      fakeVideo(
        showPlayIcon: false,
        Builder(
          builder: (context) => MobilePlayerControls(
            labels: labels,
            isLive: true,
            canZap: true,
            choices: choices,
            guide: guide,
            onGuide: () => showEpgGuide(
              context,
              channelTitle: 'Nova Deportes 1',
              schedule: _schedule,
              now: _now,
            ),
            onBack: () {},
            onChannels: () => showChannelList(
              context,
              channels: _channels,
              currentId: 104,
              programmes: _programmes,
              onPick: (_) {},
            ),
            onPreviousChannel: () {},
            onNextChannel: () {},
            onSubtitles: () {},
            onAudio: () {},
            onToggleFit: () {},
            onPictureInPicture: () {},
            child: Builder(
              builder: (context) {
                final theme = MaterialVideoControlsTheme.of(context).normal;
                return ColoredBox(
                  color: const Color(0x99000000),
                  child: SafeArea(
                    child: Column(
                      children: [
                        Padding(
                          padding: theme.topButtonBarMargin,
                          child: Row(children: theme.topButtonBar),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            for (final w in theme.primaryButtonBar)
                              if (w is MaterialPlayOrPauseButton)
                                const Icon(
                                  Icons.pause,
                                  size: 56,
                                  color: Colors.white,
                                )
                              else
                                w,
                          ],
                        ),
                        const Spacer(),
                        Padding(
                          padding: theme.bottomButtonBarMargin,
                          child: Row(children: theme.bottomButtonBar),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await shotScreenshot(tester, 'android-21-live-player-epg', 2.625);

    await tester.tap(find.byTooltip('Guía'));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'android-22-epg-guide-panel', 2.625);

    // Close the panel from the dimmed side, then open the channels.
    await tester.tapAt(const Offset(60, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Canales'));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'android-23-channel-list-epg', 2.625);
  });
}

/// The Windows live controls with the EPG line and the guide button.
/// media_kit's own buttons get static substitutes, as in the other
/// Windows shots.
void _windowsEpgSuite() {
  testScreenshots('windows live player EPG screenshot', (tester) async {
    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final labels = ValueNotifier(
      const EpisodeLabels(current: 'Nova Deportes 1'),
    );
    final choices = ValueNotifier<TrackChoices>((
      audio: false,
      subtitles: false,
    ));
    final guide = _guide();
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);
    addTearDown(guide.dispose);
    final theme = desktopControlsTheme(
      actions: DesktopShortcutActions(
        play: () {},
        pause: () {},
        playOrPause: () {},
        seek: (_) {},
        volume: (_) {},
        toggleFullscreen: () {},
        exitFullscreen: () {},
        isFullscreen: () => false,
        close: () {},
      ),
      isLive: true,
      labels: labels,
      onBack: () {},
      onSubtitles: () {},
      onAudio: () {},
      onToggleFit: () {},
      choices: choices,
      onPreviousChannel: () {},
      onNextChannel: () {},
      onChannels: () {},
      guide: guide,
      onGuide: () {},
    );

    Widget substitute(Widget w) => switch (w) {
      // The app wraps media_kit's buttons in a focus ring.
      FocusRing(:final borderRadius, :final child) => FocusRing(
        borderRadius: borderRadius,
        child: substitute(child),
      ),
      DecoratedBox(:final decoration, :final child?) => DecoratedBox(
        decoration: decoration,
        child: substitute(child),
      ),
      MaterialDesktopPlayOrPauseButton() => IconButton(
        icon: const Icon(Icons.pause),
        color: Colors.white,
        onPressed: () {},
      ),
      MaterialDesktopVolumeButton() => IconButton(
        icon: const Icon(Icons.volume_up),
        color: Colors.white,
        onPressed: () {},
      ),
      MaterialDesktopFullscreenButton() => IconButton(
        icon: const Icon(Icons.fullscreen),
        color: Colors.white,
        onPressed: () {},
      ),
      _ => w,
    };

    await tester.pumpWidget(
      fakeVideo(
        showPlayIcon: false,
        ColoredBox(
          color: const Color(0x99000000),
          child: Column(
            children: [
              SafeArea(child: Row(children: theme.topButtonBar)),
              const Spacer(),
              Row(
                children: [
                  for (final w in theme.bottomButtonBar) substitute(w),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await shotScreenshot(tester, 'windows-20-live-player-epg', 1);
  });
}

void main() {
  if (screenshotsDir == null) {
    test(
      'player EPG screenshots skipped (SCREENSHOTS_DIR not set)',
      () {},
      skip: true,
    );
    return;
  }
  _androidEpgSuite();
  _windowsEpgSuite();
}
