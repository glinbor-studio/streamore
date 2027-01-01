/// Decides when the position and length the player reports belong to
/// the item on screen again, after the queue moved to another one.
///
/// When an episode ends and the next one starts on its own, the player
/// can still report where the previous one ended for a moment. Saved
/// against the next episode, that position marked it as watched.
class ItemSwitchGuard {
  Duration? _outgoingPosition;
  Duration? _outgoingDuration;

  /// The queue moved on from an item that was at [position] of
  /// [duration].
  void onSwitch(Duration position, Duration duration) {
    _outgoingPosition = position;
    _outgoingDuration = duration;
  }

  /// True when [position] of [duration] can be saved for the current
  /// item: the new item reported its own length, or it went back to a
  /// position clearly before where the previous one was.
  bool settled(Duration position, Duration duration) {
    final outgoingPosition = _outgoingPosition;
    final outgoingDuration = _outgoingDuration;
    if (outgoingPosition == null || outgoingDuration == null) return true;
    if (duration <= Duration.zero) return false;
    final fresh =
        duration != outgoingDuration ||
        position < outgoingPosition - const Duration(seconds: 2);
    if (fresh) {
      _outgoingPosition = null;
      _outgoingDuration = null;
    }
    return fresh;
  }
}
