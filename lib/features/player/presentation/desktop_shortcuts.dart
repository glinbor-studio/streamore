import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Callbacks used by the desktop player keyboard shortcuts.
///
/// Keeping them in one place makes the Windows controls testable without
/// creating a real Video widget.
class DesktopShortcutActions {
  /// Creates the actions for the current player screen.
  const new({
    required this.play,
    required this.pause,
    required this.playOrPause,
    required this.seek,
    required this.volume,
    required this.toggleFullscreen,
    required this.exitFullscreen,
    required this.isFullscreen,
    required this.close,
    this.nextEpisode,
    this.previousEpisode,
  });

  /// Starts playback.
  final VoidCallback play;

  /// Pauses playback.
  final VoidCallback pause;

  /// Toggles playback.
  final VoidCallback playOrPause;

  /// Seeks by delta, clamped to the media duration by the caller.
  final void Function(Duration delta) seek;

  /// Changes the volume by delta percentage points.
  final void Function(double delta) volume;

  /// Toggles full screen mode.
  final VoidCallback toggleFullscreen;

  /// Leaves full screen mode.
  final VoidCallback exitFullscreen;

  /// Whether the player is currently in full screen mode.
  final bool Function() isFullscreen;

  /// Leaves the player screen.
  final VoidCallback close;

  /// Plays the next episode, when there is one.
  final VoidCallback? nextEpisode;

  /// Plays the previous episode, when there is one.
  final VoidCallback? previousEpisode;
}

/// Desktop shortcuts: arrows seek 10 seconds, `N`/`P` change episode,
/// `F` or `F11` toggle full screen.
Map<ShortcutActivator, VoidCallback> desktopShortcuts(
  DesktopShortcutActions actions,
) {
  void next() => actions.nextEpisode?.call();
  void previous() => actions.previousEpisode?.call();

  return {
    const SingleActivator(LogicalKeyboardKey.mediaPlay): actions.play,
    const SingleActivator(LogicalKeyboardKey.mediaPause): actions.pause,
    const SingleActivator(LogicalKeyboardKey.mediaPlayPause):
        actions.playOrPause,
    const SingleActivator(LogicalKeyboardKey.mediaTrackNext): next,
    const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious): previous,
    const SingleActivator(LogicalKeyboardKey.space): actions.playOrPause,
    const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
        actions.seek(const Duration(seconds: -10)),
    const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
        actions.seek(const Duration(seconds: 10)),
    const SingleActivator(LogicalKeyboardKey.arrowUp): () => actions.volume(5),
    const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
        actions.volume(-5),
    const SingleActivator(LogicalKeyboardKey.keyN): next,
    const SingleActivator(LogicalKeyboardKey.keyP): previous,
    const SingleActivator(LogicalKeyboardKey.keyF): actions.toggleFullscreen,
    const SingleActivator(LogicalKeyboardKey.f11): actions.toggleFullscreen,
    const SingleActivator(LogicalKeyboardKey.escape): () {
      if (actions.isFullscreen()) {
        actions.exitFullscreen();
      } else {
        actions.close();
      }
    },
  };
}
