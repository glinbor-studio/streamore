import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Talks to the Android picture-in-picture support in `MainActivity`.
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
  }) async {
    try {
      return await _channel.invokeMethod<bool>('enter', {
            'aspectRatio': aspectRatio,
            'playing': playing,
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

  /// Keeps the centred button in the floating window in step with
  /// playback: pause while playing, play while paused.
  Future<void> setPlaying({
    required bool playing,
    required double aspectRatio,
  }) async {
    try {
      await _channel.invokeMethod<void>('setPlaying', {
        'playing': playing,
        'aspectRatio': aspectRatio,
      });
    } on Object {
      // No PiP on this device: nothing to keep in step.
    }
  }

  /// Reports entering (`true`) and leaving (`false`) the floating
  /// window, so the player can hide and restore its controls, and
  /// taps on the centred pause/play button inside it. Pass no
  /// handlers to stop listening.
  void setHandlers({
    void Function(bool inPictureInPicture)? onModeChanged,
    VoidCallback? onPlayPause,
  }) {
    if (onModeChanged == null && onPlayPause == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'modeChanged':
          onModeChanged?.call(call.arguments == true);
        case 'playPause':
          onPlayPause?.call();
      }
    });
  }
}
