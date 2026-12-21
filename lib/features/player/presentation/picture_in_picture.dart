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
  Future<bool> enter({required double aspectRatio}) async {
    try {
      return await _channel.invokeMethod<bool>('enter', {
            'aspectRatio': aspectRatio,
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

  /// Reports entering (`true`) and leaving (`false`) the floating
  /// window, so the player can hide and restore its controls. Pass
  /// null to stop listening.
  void setModeChangedHandler(void Function(bool inPictureInPicture)? handler) {
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'modeChanged') handler(call.arguments == true);
    });
  }
}
