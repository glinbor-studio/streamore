// Renders the player of series and movies on each device, with the real
// buttons of the app over a fake video, and the spinner while it loads.
// The live player is in player_screenshots_test.dart.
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
import 'package:streamora/features/player/presentation/player_spinner.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

import 'screenshot_harness.dart';

const _scenes = {
  'episode-first': EpisodeLabels(
    current: 'Señal carmesí · Ep. 1: Viaje roto',
    next: '2',
  ),
  'episode-middle': EpisodeLabels(
    current: 'Señal carmesí · Ep. 2: Horizonte vacío',
    previous: '1',
    next: '3',
  ),
  'movie': EpisodeLabels(current: 'Sintel'),
};

const Widget _download = IconButton(
  icon: Icon(Icons.download_outlined),
  color: Colors.white,
  onPressed: _nothing,
);

void _nothing() {}

/// media_kit's own buttons need a loaded video: a still copy takes their
/// place. Every other button is the real one.
Widget _still(Widget w) => switch (w) {
  // The app wraps media_kit's buttons in a focus ring.
  FocusRing(:final borderRadius, :final child) => FocusRing(
    borderRadius: borderRadius,
    child: _still(child),
  ),
  DecoratedBox(:final decoration, :final child?) => DecoratedBox(
    decoration: decoration,
    child: _still(child),
  ),
  MaterialPlayOrPauseButton() => const Icon(
    Icons.pause,
    size: 56,
    color: Colors.white,
  ),
  MaterialPositionIndicator() ||
  MaterialDesktopPositionIndicator() => const Text(
    '06:00 / 15:00',
    style: TextStyle(color: Colors.white, fontSize: 12),
  ),
  MaterialDesktopPlayOrPauseButton() => _stillButton(Icons.pause),
  MaterialDesktopVolumeButton() => _stillButton(Icons.volume_up),
  MaterialDesktopFullscreenButton() => _stillButton(Icons.fullscreen),
  _ => w,
};

Widget _stillButton(IconData icon) => IconButton(
  icon: Icon(icon),
  iconSize: 28,
  color: Colors.white,
  onPressed: _nothing,
);

/// The bars where media_kit puts them, over its dark layer.
Widget _bars({
  required List<Widget> top,
  required EdgeInsets topMargin,
  required List<Widget> bottom,
  required EdgeInsets bottomMargin,
  List<Widget> middle = const [],
}) => ColoredBox(
  color: const Color(0x99000000),
  child: SafeArea(
    child: Column(
      children: [
        Padding(
          padding: topMargin,
          child: Row(children: top),
        ),
        const Spacer(),
        Row(children: [for (final w in middle) _still(w)]),
        const Spacer(),
        Padding(
          padding: bottomMargin,
          child: Column(
            children: [
              const LinearProgressIndicator(
                value: 0.4,
                minHeight: 4,
                backgroundColor: Colors.white24,
              ),
              Row(children: [for (final w in bottom) _still(w)]),
            ],
          ),
        ),
      ],
    ),
  ),
);

Widget _mobile(
  ValueListenable<EpisodeLabels> labels,
  ValueListenable<TrackChoices> choices, {
  required bool tv,
}) => MobilePlayerControls(
  labels: labels,
  isLive: false,
  canZap: false,
  choices: choices,
  download: _download,
  onBack: _nothing,
  onChannels: _nothing,
  onPreviousChannel: _nothing,
  onNextChannel: _nothing,
  onSubtitles: _nothing,
  onAudio: _nothing,
  onToggleFit: _nothing,
  onPictureInPicture: tv ? null : _nothing,
  child: Builder(
    builder: (context) {
      final theme = MaterialVideoControlsTheme.of(context).normal;
      return _bars(
        top: theme.topButtonBar,
        topMargin: theme.topButtonBarMargin,
        middle: theme.primaryButtonBar,
        bottom: theme.bottomButtonBar,
        bottomMargin: theme.bottomButtonBarMargin,
      );
    },
  ),
);

MaterialDesktopVideoControlsThemeData _desktopTheme(
  ValueListenable<EpisodeLabels> labels,
  ValueListenable<TrackChoices> choices,
) => desktopControlsTheme(
  actions: DesktopShortcutActions(
    play: _nothing,
    pause: _nothing,
    playOrPause: _nothing,
    seek: (_) {},
    volume: (_) {},
    toggleFullscreen: _nothing,
    exitFullscreen: _nothing,
    isFullscreen: () => false,
    close: _nothing,
  ),
  isLive: false,
  labels: labels,
  choices: choices,
  download: _download,
  onBack: _nothing,
  onSubtitles: _nothing,
  onAudio: _nothing,
  onToggleFit: _nothing,
);

Widget _desktop(
  ValueListenable<EpisodeLabels> labels,
  ValueListenable<TrackChoices> choices,
) {
  final theme = _desktopTheme(labels, choices);
  return _bars(
    top: theme.topButtonBar,
    topMargin: theme.topButtonBarMargin,
    bottom: theme.bottomButtonBar,
    bottomMargin: theme.bottomButtonBarMargin,
  );
}

void _suite(String platform, Size size, double dpr, {bool desktop = false}) {
  testScreenshots('$platform video player screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    tester.view
      ..physicalSize = size * dpr
      ..devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    final labels = ValueNotifier(const EpisodeLabels());
    final choices = ValueNotifier<TrackChoices>((audio: true, subtitles: true));
    addTearDown(labels.dispose);
    addTearDown(choices.dispose);

    await tester.pumpWidget(
      fakeVideo(
        showPlayIcon: false,
        desktop
            ? _desktop(labels, choices)
            : _mobile(labels, choices, tv: platform == 'tv'),
      ),
    );
    for (final MapEntry(key: scene, value: shown) in _scenes.entries) {
      labels.value = shown;
      await shotScreenshot(tester, '$platform-49-player-$scene', dpr);
    }

    // The spinner never settles: always the same moment of its turn.
    final starting = ValueNotifier(true);
    final buffering = ValueNotifier(false);
    addTearDown(starting.dispose);
    addTearDown(buffering.dispose);
    await tester.pumpWidget(
      fakeVideo(
        showPlayIcon: false,
        ColoredBox(
          color: Colors.black,
          child: desktop
              ? Center(
                  child: Builder(
                    builder: _desktopTheme(
                      labels,
                      choices,
                    ).bufferingIndicatorBuilder!,
                  ),
                )
              : PlayerSpinner(starting: starting, buffering: buffering),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await captureScreenshot(tester, '$platform-49-player-loading', dpr);
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _suite('android', const Size(892, 412), 2.625);
  _suite('tv', const Size(960, 540), 2);
  _suite('windows', const Size(1280, 800), 1, desktop: true);
}
