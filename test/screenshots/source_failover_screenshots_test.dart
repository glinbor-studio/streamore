// Renders the live player with the «Probando otra fuente» notice
// over the real controls and demo data, no live player: the blue
// selector-style pill below the top bar while another copy of the
// channel is being tried.
//
// Separate file on purpose: the screenshots action copies the PR
// tests onto the base to render the "before" side, and the notice
// widget does not exist there yet, so this file fails to load on
// the base and its screens publish as new while the rest still
// render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/desktop_video_controls.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/mobile_player_controls.dart';
import 'package:streamora/features/player/presentation/source_failover_notice.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

import 'screenshot_harness.dart';

/// The notice as the player stacks it: below the top control bar,
/// centred over the video, ignoring touches.
Widget _notice() => const Positioned.fill(
  child: IgnorePointer(
    child: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: 64),
          child: SourceFailoverNotice(qualityLabel: 'HD'),
        ),
      ),
    ),
  ),
);

/// The mobile live controls in landscape with the notice over them.
/// media_kit's play/pause button needs a live player, so the
/// primary bar keeps the real zapping buttons and a static pause
/// icon in its place.
void _androidSuite() {
  testScreenshots('android live player source failover notice', (tester) async {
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
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);

    await tester.pumpWidget(
      fakeVideo(
        showPlayIcon: false,
        Stack(
          fit: StackFit.expand,
          children: [
            Builder(
              builder: (context) => MobilePlayerControls(
                labels: labels,
                isLive: true,
                canZap: true,
                choices: choices,
                onBack: () {},
                onChannels: () {},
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
            _notice(),
          ],
        ),
      ),
    );
    await shotScreenshot(tester, 'android-24-source-failover', 2.625);
  });
}

/// The Windows live controls with the notice over them. media_kit's
/// own buttons get static substitutes, as in the movie controls
/// shot.
void _windowsSuite() {
  testScreenshots('windows live player source failover notice', (tester) async {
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
        Stack(
          fit: StackFit.expand,
          children: [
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
            _notice(),
          ],
        ),
      ),
    );
    await shotScreenshot(tester, 'windows-21-source-failover', 1);
  });
}

void main() {
  if (screenshotsDir == null) {
    test(
      'source failover screenshots skipped (SCREENSHOTS_DIR not set)',
      () {},
      skip: true,
    );
    return;
  }
  _androidSuite();
  _windowsSuite();
}
