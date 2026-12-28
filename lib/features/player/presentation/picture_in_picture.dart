import 'package:flutter/services.dart';

/// Talks to the Android playback support in `MainActivity`:
/// picture-in-picture, the media session and television detection.
///
/// Every call degrades quietly on a device without the feature (or on
/// another platform, where the channel does not exist): `enter` reports
/// false and the player simply stays full-screen.
class PictureInPictureChannel {
  /// Creates the channel; the argument exists for tests.
  const new([
    this._channel = const MethodChannel(
      'dev.streamora.streamora/picture_in_picture',
    ),
  ]);

  final MethodChannel _channel;

  /// Moves the activity into the floating window. False when the
  /// device cannot, so the caller can say so and carry on.
  Future<bool> enter({
    required double aspectRatio,
    required bool playing,
    bool hasPrevious = false,
    bool hasNext = false,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('enter', {
            'aspectRatio': aspectRatio,
            'playing': playing,
            'hasPrevious': hasPrevious,
            'hasNext': hasNext,
          }) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Arms (or disarms) entering the floating window on its own when
  /// the user leaves the app while a video plays.
  Future<void> setAutoEnter({
    required bool enabled,
    required double aspectRatio,
  }) async {
    try {
      await _channel.invokeMethod<void>('setAutoEnter', {
        'enabled': enabled,
        'aspectRatio': aspectRatio,
      });
    } on Object {
      // No PiP on this device: leaving the app behaves as before.
    }
  }

  /// Keeps the buttons in the floating window in step with
  /// playback: pause while playing, play while paused, and the
  /// previous/next episode buttons for series.
  Future<void> setPlaying({
    required bool playing,
    required double aspectRatio,
    bool hasPrevious = false,
    bool hasNext = false,
    String? title,
    String? subtitle,
  }) async {
    try {
      await _channel.invokeMethod<void>('setPlaying', {
        'playing': playing,
        'aspectRatio': aspectRatio,
        'hasPrevious': hasPrevious,
        'hasNext': hasNext,
        'title': title,
        'subtitle': subtitle,
      });
    } on Object {
      // No PiP on this device: nothing to keep in step.
    }
  }

  /// Reports entering (`true`) and leaving (`false`) the floating
  /// window, so the player can hide and restore its controls, and
  /// taps on the pause/play and previous/next episode buttons
  /// inside it. Pass no handlers to stop listening.
  /// Whether this Android device is a television, where back must
  /// leave the player instead of floating it and the PiP button
  /// makes no sense.
  Future<bool> isTelevision() async {
    try {
      return await _channel.invokeMethod<bool>('isTelevision') ?? false;
    } on Object {
      return false;
    }
  }

  /// Registers the callbacks Android can call back into.
  void setHandlers({
    void Function(bool inPictureInPicture)? onModeChanged,
    void Function()? onPlayPause,
    void Function()? onPrevious,
    void Function()? onNext,
    void Function()? onPlay,
    void Function()? onPause,
    void Function()? onStop,
    void Function(Duration position)? onSeek,
  }) {
    if (onModeChanged == null &&
        onPlayPause == null &&
        onPrevious == null &&
        onNext == null &&
        onPlay == null &&
        onPause == null &&
        onStop == null &&
        onSeek == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'modeChanged':
          onModeChanged?.call(call.arguments == true);
        case 'playPause':
          onPlayPause?.call();
        case 'previous':
          onPrevious?.call();
        case 'next':
          onNext?.call();
        case 'play':
          onPlay?.call();
        case 'pause':
          onPause?.call();
        case 'stop':
          onStop?.call();
        case 'seek':
          if (call.arguments case final int ms) {
            onSeek?.call(Duration(milliseconds: ms));
          }
      }
    });
  }
}
