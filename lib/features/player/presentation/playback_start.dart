/// Completes when playback can be noticed: at the first picture or,
/// for channels with sound only, once the position has moved on.
Future<void> playbackStart({
  required Future<void> firstFrame,
  required Stream<Duration> positions,
}) {
  Duration? first;
  final sound = positions.firstWhere((position) {
    // Live streams start at any position, not at zero.
    if (position == Duration.zero) return false;
    final from = first ??= position;
    return position - from >= const Duration(seconds: 2);
  }, orElse: () => Duration.zero);
  return Future.any([firstFrame, sound]);
}
