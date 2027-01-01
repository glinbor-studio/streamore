import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Callbacks used by the television remote in the player.
class RemotePlayerActions {
  /// Creates the actions for the current player screen.
  const new({
    required this.play,
    required this.pause,
    required this.playOrPause,
    required this.stop,
    required this.seek,
    required this.volume,
    required this.next,
    required this.previous,
    required this.showChannels,
    required this.showGuide,
    required this.showOptions,
  });

  /// Starts playback.
  final VoidCallback play;

  /// Pauses playback.
  final VoidCallback pause;

  /// Toggles playback and shows or hides the controls.
  final VoidCallback playOrPause;

  /// Stops playback in place (pause, keeping the position).
  final VoidCallback stop;

  /// Seeks by delta in VOD.
  final void Function(Duration delta) seek;

  /// Changes the volume by delta percentage points in VOD.
  final void Function(double delta) volume;

  /// Next channel when zapping, or next episode.
  final VoidCallback next;

  /// Previous channel when zapping, or previous episode.
  final VoidCallback previous;

  /// Opens the channel list in live TV.
  final VoidCallback showChannels;

  /// Opens the programme guide in live TV.
  final VoidCallback showGuide;

  /// Opens player options: tracks, image fit, channels and guide.
  final VoidCallback showOptions;
}

/// Remote keys for the player, around the video and its controls.
///
/// OK toggles pause, channel and media keys zap or change episode,
/// arrows zap and open guide/channels in live TV and seek/change
/// volume in VOD, and the menu key opens the player options, which
/// is how audio and subtitle tracks stay reachable without touch.
///
/// When a control button itself has focus, OK and the arrows belong
/// to that button and to focus traversal; only channel, media and
/// menu keys are taken. Panels opened from here are routes above
/// this widget, so their own D-pad walk is untouched.
class RemotePlayerShortcuts extends StatelessWidget {
  /// Creates the remote key handler around [child].
  const new({
    required this.actions,
    required this.isLive,
    required this.child,
    this.enabled = true,
    super.key,
  });

  /// False on Windows: the desktop controls bring their own keyboard
  /// shortcuts, and this handler would take the focus from them.
  final bool enabled;

  /// What each remote key does.
  final RemotePlayerActions actions;

  /// Live TV: arrows zap and open guide/channels instead of seeking.
  final bool isLive;

  /// The player.
  final Widget child;

  bool get _controlFocused {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    var found = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is IconButton ||
          widget is FilledButton ||
          widget is OutlinedButton ||
          widget is TextButton ||
          widget is InkWell ||
          widget is InkResponse) {
        found = true;
      }
      return !found;
    });
    return found;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final repeat = event is KeyRepeatEvent;

    // Keys that always belong to the remote, focus or not.
    final always = switch (key) {
      LogicalKeyboardKey.mediaPlay => actions.play,
      LogicalKeyboardKey.mediaPause => actions.pause,
      LogicalKeyboardKey.mediaPlayPause => actions.playOrPause,
      LogicalKeyboardKey.mediaStop => actions.stop,
      LogicalKeyboardKey.mediaTrackNext => actions.next,
      LogicalKeyboardKey.mediaTrackPrevious => actions.previous,
      LogicalKeyboardKey.channelUp => actions.next,
      LogicalKeyboardKey.channelDown => actions.previous,
      LogicalKeyboardKey.contextMenu => actions.showOptions,
      LogicalKeyboardKey.info when isLive => actions.showGuide,
      LogicalKeyboardKey.guide when isLive => actions.showGuide,
      _ => null,
    };
    if (always != null) {
      if (!repeat ||
          key == LogicalKeyboardKey.channelUp ||
          key == LogicalKeyboardKey.channelDown) {
        always();
      }
      return KeyEventResult.handled;
    }

    // OK and arrows belong to a focused control button.
    if (_controlFocused) return KeyEventResult.ignored;

    final action = switch (key) {
      LogicalKeyboardKey.enter ||
      LogicalKeyboardKey.select ||
      LogicalKeyboardKey.space when !repeat => actions.playOrPause,
      LogicalKeyboardKey.arrowRight =>
        isLive ? actions.next : () => actions.seek(const Duration(seconds: 10)),
      LogicalKeyboardKey.arrowLeft =>
        isLive
            ? actions.previous
            : () => actions.seek(const Duration(seconds: -10)),
      LogicalKeyboardKey.arrowUp =>
        isLive ? actions.showGuide : () => actions.volume(5),
      LogicalKeyboardKey.arrowDown =>
        isLive ? actions.showChannels : () => actions.volume(-5),
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    if (!repeat ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      action();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => !enabled
      ? child
      : Focus(
          autofocus: true,
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: child,
        );
}
