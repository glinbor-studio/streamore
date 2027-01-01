import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:streamora/features/player/presentation/desktop_shortcuts.dart';
import 'package:streamora/features/player/presentation/episode_label.dart';
import 'package:streamora/features/player/presentation/keyboard_reveal.dart';
import 'package:streamora/features/player/presentation/live_badge.dart';
import 'package:streamora/features/player/presentation/track_choices.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';

const double _iconSize = 28;

Widget _barButton({
  required String key,
  required String tooltip,
  required IconData icon,
  required VoidCallback onPressed,
}) => FocusRing(
  key: Key(key),
  borderRadius: _iconSize,
  child: _halo(
    IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: _iconSize,
      color: Colors.white,
      onPressed: onPressed,
    ),
  ),
);

/// media_kit's focusable buttons, with the ring its theme leaves out:
/// it turns the focus colour off, so a Tab walk was invisible.
Widget _ringed(Widget button) =>
    FocusRing(borderRadius: _iconSize, child: _halo(button));

/// A soft dark glow behind a white button, so it reads over a light
/// picture. It suits media_kit's play button too, whose animated icon
/// takes no shadow.
Widget _halo(Widget button) => DecoratedBox(
  decoration: const BoxDecoration(
    gradient: RadialGradient(
      radius: 0.6,
      colors: [Color(0x66000000), Color(0x00000000)],
    ),
  ),
  child: button,
);

/// A skip button with the number of the episode it leads to beside it.
/// Nothing without such an episode: media_kit's own buttons stay at both ends.
Widget _skip({
  required ValueListenable<EpisodeLabels> labels,
  required bool Function(EpisodeLabels) has,
  required String? Function(EpisodeLabels) pick,
  required Widget button,
  required bool labelFirst,
}) => ValueListenableBuilder<EpisodeLabels>(
  valueListenable: labels,
  builder: (_, value, _) {
    if (!has(value)) return const SizedBox.shrink();
    final number = pick(value);
    final text = number == null
        ? null
        : Text(
            'Ep. $number',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [if (labelFirst) ?text, button, if (!labelFirst) ?text],
    );
  },
);

/// A track button that only shows when the media offers a choice;
/// without [choices] there is no known choice, so it stays hidden.
Widget _trackButton({
  required ValueListenable<TrackChoices>? choices,
  required bool Function(TrackChoices) show,
  required Widget button,
}) {
  if (choices == null) return const SizedBox.shrink();
  return ValueListenableBuilder<TrackChoices>(
    valueListenable: choices,
    builder: (_, value, _) => show(value) ? button : const SizedBox.shrink(),
  );
}

/// Theme of the Windows player controls.
///
/// Same layout as the Android controls: back arrow, title and the
/// guide and channel list (live) on top; below,
/// play, the neighbour episodes, volume, position (or EN DIRECTO with
/// the programme running now) on the left, and
/// download (when [download] is given), subtitles and audio (only when
/// the media offers a choice of tracks), image fit and full
/// screen on the right. media_kit's own
/// buttons are reused, so the hover to reveal, the clickable seek bar and the
/// scroll-to-change-volume keep working.
MaterialDesktopVideoControlsThemeData desktopControlsTheme({
  required DesktopShortcutActions actions,
  required bool isLive,
  required ValueListenable<EpisodeLabels> labels,
  required VoidCallback onBack,
  required VoidCallback onSubtitles,
  required VoidCallback onAudio,
  required VoidCallback onToggleFit,
  Widget? download,
  ValueListenable<TrackChoices>? choices,
  VoidCallback? onPreviousChannel,
  VoidCallback? onNextChannel,
  VoidCallback? onChannels,
  ValueListenable<LiveGuideState?>? guide,
  VoidCallback? onGuide,
}) {
  return MaterialDesktopVideoControlsThemeData(
    // Live streams have no timeline: no seek bar, no elapsed time.
    displaySeekBar: !isLive,
    // The desktop defaults already scroll to change volume and toggle full
    // screen on double click; only play/pause on a single click needs enabling.
    playAndPauseOnTap: true,
    keyboardShortcuts: desktopShortcuts(actions),
    controlsHoverDuration: const Duration(seconds: 4),
    // The same spinner as PlayerSpinner.
    bufferingIndicatorBuilder: (_) =>
        const CircularProgressIndicator(color: Colors.white),
    seekBarPositionColor: AppColors.accent,
    seekBarThumbColor: AppColors.accent,
    topButtonBarMargin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    topButtonBar: [
      _barButton(
        key: 'player-back',
        tooltip: 'Atrás',
        icon: Icons.arrow_back,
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
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      // Guide and channel list sit apart from the playback buttons,
      // channels last as always.
      if (onGuide != null)
        _barButton(
          key: 'player-guide',
          tooltip: 'Guía',
          icon: Icons.info_outline,
          onPressed: onGuide,
        ),
      if (onChannels != null)
        _barButton(
          key: 'player-channels',
          tooltip: 'Canales',
          icon: Icons.format_list_bulleted,
          onPressed: onChannels,
        ),
    ],
    bottomButtonBar: [
      if (onPreviousChannel != null)
        _barButton(
          key: 'player-previous-channel',
          tooltip: 'Canal anterior',
          icon: Icons.skip_previous,
          onPressed: onPreviousChannel,
        )
      else
        _skip(
          labels: labels,
          has: (l) => l.hasPrevious,
          pick: (l) => l.previous,
          labelFirst: true,
          button: _barButton(
            key: 'player-previous-episode',
            tooltip: 'Episodio anterior',
            icon: Icons.skip_previous,
            onPressed: () => actions.previousEpisode?.call(),
          ),
        ),
      _ringed(const MaterialDesktopPlayOrPauseButton()),
      if (onNextChannel != null)
        _barButton(
          key: 'player-next-channel',
          tooltip: 'Canal siguiente',
          icon: Icons.skip_next,
          onPressed: onNextChannel,
        )
      else
        _skip(
          labels: labels,
          has: (l) => l.hasNext,
          pick: (l) => l.next,
          labelFirst: false,
          button: _barButton(
            key: 'player-next-episode',
            tooltip: 'Episodio siguiente',
            icon: Icons.skip_next,
            onPressed: () => actions.nextEpisode?.call(),
          ),
        ),
      _ringed(const MaterialDesktopVolumeButton()),
      if (isLive)
        const LiveBadge()
      else
        const MaterialDesktopPositionIndicator(),
      // The now line takes the whole gap, so the buttons after it keep to
      // the right edge; beside a Spacer they got only half of it.
      if (isLive && guide != null)
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: ValueListenableBuilder<LiveGuideState?>(
                valueListenable: guide,
                builder: (_, value, _) => value == null
                    ? const SizedBox.shrink()
                    : LiveNowLine(programme: value.current, now: value.now),
              ),
            ),
          ),
        )
      else
        const Spacer(),
      if (download != null)
        KeyedSubtree(key: const Key('player-download'), child: download),
      _trackButton(
        choices: choices,
        show: (c) => c.subtitles,
        button: _barButton(
          key: 'player-subtitles',
          tooltip: 'Subtítulos',
          icon: Icons.subtitles_outlined,
          onPressed: onSubtitles,
        ),
      ),
      _trackButton(
        choices: choices,
        show: (c) => c.audio,
        button: _barButton(
          key: 'player-audio',
          tooltip: 'Audio',
          icon: Icons.audiotrack_outlined,
          onPressed: onAudio,
        ),
      ),
      _barButton(
        key: 'player-fit',
        tooltip: 'Ajustar imagen',
        icon: Icons.aspect_ratio,
        onPressed: onToggleFit,
      ),
      _ringed(const MaterialDesktopFullscreenButton()),
    ],
  );
}

/// Gives the text of the controls a soft shadow, so the title, times and
/// the programme line stay readable over a light picture. media_kit's
/// own shadow at the top and bottom is faint.
class ReadableOverVideo extends StatelessWidget {
  /// Wraps [child].
  const new({required this.child, super.key});

  /// The controls.
  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: const TextStyle(shadows: [_shadow]),
    child: child,
  );
}

const _shadow = Shadow(color: Color(0xB3000000), blurRadius: 6);

/// Builds mouse-and-keyboard controls for the Windows player.
///
/// media_kit uses this builder in the window and in full screen, so Tab
/// reveals the controls in both.
Widget desktopVideoControls({
  required VideoState state,
  required MaterialDesktopVideoControlsThemeData theme,
}) => MaterialDesktopVideoControlsTheme(
  normal: theme,
  fullscreen: theme,
  child: KeyboardRevealsControls(
    child: ReadableOverVideo(child: MaterialDesktopVideoControls(state)),
  ),
);
