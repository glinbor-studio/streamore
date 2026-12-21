/// Aspect ratio for the Android picture-in-picture window.
///
/// Android rejects ratios outside 1:2.39 to 2.39:1, so very wide or
/// very tall videos are clamped instead of failing to enter the
/// floating window. While the video size is unknown the window starts
/// at 16:9, the shape of almost everything the player shows.
double pipAspectRatio({int? width, int? height}) {
  if (width == null || height == null || width <= 0 || height <= 0) {
    return 16 / 9;
  }
  return (width / height).clamp(1 / 2.39, 2.39);
}

/// What the system back button does inside the player.
enum PlayerBackAction {
  /// Close the player and return to the previous screen.
  exit,

  /// Keep the video in the floating window instead of closing it.
  pictureInPicture,
}

/// Back floats a playing video on Android, so an accidental back press
/// (or leaving to answer a message) does not take the picture away.
/// Paused playback, and every other platform, leaves the player.
PlayerBackAction playerBackAction({
  required bool isAndroid,
  required bool isPlaying,
}) => isAndroid && isPlaying
    ? PlayerBackAction.pictureInPicture
    : PlayerBackAction.exit;
