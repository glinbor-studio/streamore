import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/skip_button_slot.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/features/player/presentation/video_controls_theme.dart';

/// Icon size of the previous/next buttons of the mobile controls.
const double _skipIconSize = 36;

/// Mobile player controls over [child] (the video).
///
/// Back arrow, title and — in live TV — the guide and the channel list
/// on top, apart from the playback buttons; previous/play/next in the
/// middle, zapping channels in live TV and skipping episodes
/// otherwise; below, the EN DIRECTO badge with the programme running
/// now or the position, download, subtitles and audio
/// (only when the media offers a choice of tracks), image fit and, on
/// Android, picture-in-picture.
///
/// Split out of the player screen so the screenshot tests can render
/// the real controls with demo data and no live player.
class MobilePlayerControls extends StatelessWidget {
  /// Creates the controls.
  const new({
    required this.child,
    required this.labels,
    required this.isLive,
    required this.canZap,
    required this.choices,
    required this.onBack,
    required this.onChannels,
    required this.onPreviousChannel,
    required this.onNextChannel,
    required this.onSubtitles,
    required this.onAudio,
    required this.onToggleFit,
    this.download,
    this.initialVolume,
    this.initialBrightness,
    this.onVolumeChanged,
    this.onBrightnessChanged,
    this.onPictureInPicture,
    this.guide,
    this.onGuide,
    super.key,
  });

  /// The video the controls float over.
  final Widget child;

  /// Title of what is playing, plus neighbour episode numbers.
  final ValueListenable<EpisodeLabels> labels;

  /// Live TV: no seek bar, EN DIRECTO badge instead of the position.
  final bool isLive;

  /// Whether previous/next zap channels and the list button shows.
  final bool canZap;

  /// Which track buttons have something to choose.
  final ValueListenable<TrackChoices> choices;

  /// Leaves the player.
  final VoidCallback onBack;

  /// Opens the channel list.
  final VoidCallback onChannels;

  /// Goes to the previous channel or episode.
  final VoidCallback onPreviousChannel;

  /// Goes to the next channel or episode.
  final VoidCallback onNextChannel;

  /// Opens the subtitle picker.
  final VoidCallback onSubtitles;

  /// Opens the audio picker.
  final VoidCallback onAudio;

  /// Toggles how the image fits the screen.
  final VoidCallback onToggleFit;

  /// Download button for movies and episodes; null for live TV.
  final Widget? download;

  /// Volume the swipe gesture starts from.
  final double? initialVolume;

  /// Brightness the swipe gesture starts from.
  final double? initialBrightness;

  /// Volume swipe changed.
  final void Function(double)? onVolumeChanged;

  /// Brightness swipe changed.
  final void Function(double)? onBrightnessChanged;

  /// Enters picture-in-picture; null when unavailable.
  final VoidCallback? onPictureInPicture;

  /// Programme running now, next to EN DIRECTO; null without guide
  /// data or outside live TV. A notifier because media_kit does not
  /// rebuild its controls when the theme changes, like [labels].
  final ValueListenable<LiveGuideState?>? guide;

  /// Opens the guide panel; null hides the info button.
  final VoidCallback? onGuide;

  Widget _neighbourLabel(String? Function(EpisodeLabels) pick) =>
      ValueListenableBuilder<EpisodeLabels>(
        valueListenable: labels,
        builder: (_, value, _) {
          final number = pick(value);
          return number == null
              ? const SizedBox.shrink()
              : Text(
                  'Ep. $number',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                );
        },
      );

  /// media_kit's own skip buttons also show at both ends of the series.
  Widget _episodeSkip({
    required bool Function(EpisodeLabels) has,
    required String? Function(EpisodeLabels) number,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => ValueListenableBuilder<EpisodeLabels>(
    valueListenable: labels,
    builder: (_, value, _) => SkipButtonSlot(
      visible: has(value),
      label: _neighbourLabel(number),
      button: Tooltip(
        message: tooltip,
        child: MaterialCustomButton(
          icon: Icon(icon, size: _skipIconSize),
          onPressed: onPressed,
        ),
      ),
    ),
  );

  Widget _trackButton({
    required bool Function(TrackChoices) show,
    required IconData icon,
    required VoidCallback onPressed,
  }) => ValueListenableBuilder<TrackChoices>(
    valueListenable: choices,
    builder: (_, value, _) => show(value)
        ? MaterialCustomButton(icon: Icon(icon), onPressed: onPressed)
        : const SizedBox.shrink(),
  );

  @override
  Widget build(BuildContext context) {
    return mobileVideoControlsTheme(
      child,
      displaySeekBar: !isLive,
      initialVolume: initialVolume,
      initialBrightness: initialBrightness,
      onVolumeChanged: onVolumeChanged,
      onBrightnessChanged: onBrightnessChanged,
      topButtonBar: [
        MaterialCustomButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onBack,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ValueListenableBuilder<EpisodeLabels>(
            valueListenable: labels,
            builder: (_, value, _) => Text(
              value.current ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        // Guide and channel list sit apart from the playback buttons,
        // top right, channels last as always.
        if (onGuide != null)
          Tooltip(
            message: 'Guía',
            child: MaterialCustomButton(
              icon: const Icon(Icons.info_outline),
              onPressed: onGuide!,
            ),
          ),
        if (canZap)
          Tooltip(
            message: 'Canales',
            child: MaterialCustomButton(
              icon: const Icon(Icons.format_list_bulleted),
              onPressed: onChannels,
            ),
          ),
      ],
      topButtonBarMargin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      bottomButtonBar: [
        if (isLive) const LiveBadge() else const MaterialPositionIndicator(),
        if (isLive && guide != null)
          Expanded(
            child: ValueListenableBuilder<LiveGuideState?>(
              valueListenable: guide!,
              builder: (_, value, _) => value == null
                  ? const SizedBox.shrink()
                  : LiveNowLine(programme: value.current, now: value.now),
            ),
          )
        else
          const Spacer(),
        ?download,
        _trackButton(
          show: (c) => c.subtitles,
          icon: Icons.subtitles_outlined,
          onPressed: onSubtitles,
        ),
        _trackButton(
          show: (c) => c.audio,
          icon: Icons.audiotrack_outlined,
          onPressed: onAudio,
        ),
        MaterialCustomButton(
          icon: const Icon(Icons.aspect_ratio),
          onPressed: onToggleFit,
        ),
        // The PiP button itself is appended by mobileVideoControlsTheme
        // on Android.
      ],
      onPictureInPicture: onPictureInPicture,
      primaryButtonBar: [
        const Spacer(flex: 2),
        if (canZap)
          Tooltip(
            message: 'Canal anterior',
            child: MaterialCustomButton(
              icon: const Icon(Icons.skip_previous, size: _skipIconSize),
              onPressed: onPreviousChannel,
            ),
          )
        else
          _episodeSkip(
            has: (l) => l.hasPrevious,
            number: (l) => l.previous,
            tooltip: 'Episodio anterior',
            icon: Icons.skip_previous,
            onPressed: onPreviousChannel,
          ),
        const Spacer(),
        const MaterialPlayOrPauseButton(iconSize: 56),
        const Spacer(),
        if (canZap)
          Tooltip(
            message: 'Canal siguiente',
            child: MaterialCustomButton(
              icon: const Icon(Icons.skip_next, size: _skipIconSize),
              onPressed: onNextChannel,
            ),
          )
        else
          _episodeSkip(
            has: (l) => l.hasNext,
            number: (l) => l.next,
            tooltip: 'Episodio siguiente',
            icon: Icons.skip_next,
            onPressed: onNextChannel,
          ),
        const Spacer(flex: 2),
      ],
    );
  }
}
