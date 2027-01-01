// Renders the real live player controls and channel panel with demo
// data and no live player, so the screenshots action shows the channel
// button top right, the panel it opens and the audio/subtitle buttons
// hidden when there is no track choice.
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
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/channel_list_panel.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/mobile_player_controls.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

import 'screenshot_harness.dart';

/// Demo channels, as the live screen hands them to the player: clean
/// name, quality as subtitle, no logo.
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

ValueNotifier<TrackChoices> _noChoice() =>
    ValueNotifier((audio: false, subtitles: false));

/// The mobile live controls in landscape, then the channel panel the
/// top-right button opens. media_kit's play/pause button needs a live
/// player, so the primary bar keeps the real zapping buttons and a
/// static pause icon in its place.
void _androidLiveSuite() {
  testScreenshots('android live player controls and channel list', (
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
    final choices = _noChoice();
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);

    await tester.pumpWidget(
      fakeVideo(
        showPlayIcon: false,
        Builder(
          builder: (context) => MobilePlayerControls(
            labels: labels,
            isLive: true,
            canZap: true,
            choices: choices,
            onBack: () {},
            onChannels: () => showChannelList(
              context,
              channels: _channels,
              currentId: 104,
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
    await shotScreenshot(tester, 'android-19-live-player-controls', 2.625);

    await tester.tap(find.byTooltip('Canales'));
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'android-20-channel-list', 2.625);
  });
}

/// The Windows live controls: channel list top right, EN DIRECTO below
/// and no audio/subtitle buttons without a track choice. media_kit's
/// own buttons get static substitutes, as in the movie controls shot.
void _windowsLiveSuite() {
  testScreenshots('windows live player controls screenshot', (tester) async {
    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final labels = ValueNotifier(
      const EpisodeLabels(current: 'Nova Deportes 1'),
    );
    final choices = _noChoice();
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);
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
    await shotScreenshot(tester, 'windows-19-live-player-controls', 1);
  });
}

void main() {
  if (screenshotsDir == null) {
    test(
      'player screenshots skipped (SCREENSHOTS_DIR not set)',
      () {},
      skip: true,
    );
    return;
  }
  _androidLiveSuite();
  _windowsLiveSuite();
}
