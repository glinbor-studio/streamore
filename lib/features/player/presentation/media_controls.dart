import 'package:flutter/services.dart';

/// Talks to the media controls of Windows: the media keys and the panel with
/// the title, which work while another app has the focus.
///
/// Every call degrades quietly where they do not exist.
class MediaControlsChannel {
  /// Creates the channel.
  const new();

  static const _channel = MethodChannel(
    'dev.streamora.streamora/media_controls',
  );

  /// Shows what is open in the player and which buttons it accepts.
  Future<void> update({
    required bool playing,
    required bool hasPrevious,
    required bool hasNext,
    required String title,
    String? subtitle,
  }) => _invoke('update', {
    'playing': playing,
    'hasPrevious': hasPrevious,
    'hasNext': hasNext,
    'title': title,
    'subtitle': subtitle,
  });

  /// Calls back when a button is pressed, until [clear].
  void listen({
    required void Function() onPlay,
    required void Function() onPause,
    required void Function() onPrevious,
    required void Function() onNext,
  }) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'play':
          onPlay();
        case 'pause':
          onPause();
        case 'previous':
          onPrevious();
        case 'next':
          onNext();
      }
    });
  }

  /// Takes Streamore off the media controls and stops listening.
  Future<void> clear() {
    _channel.setMethodCallHandler(null);
    return _invoke('clear');
  }

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on Object {
      // Without them the player still has its own controls and keys.
    }
  }
}
