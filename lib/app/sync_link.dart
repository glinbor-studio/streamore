import 'package:flutter/services.dart';
import 'package:meta/meta.dart';
import 'package:streamora/features/auth/data/phone_sign_in_server.dart';

/// Where the other device waits and the code that protects what is sent.
@immutable
class SyncLink {
  /// Creates the link.
  const new({required this.address, required this.code});

  /// Reads `streamore://sync/<address>:<port>/<code>`; null when it is
  /// anything else. Any page can open such a link, so only addresses of the
  /// home network are accepted.
  static SyncLink? parse(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'streamore' || uri.host != 'sync') {
      return null;
    }
    final match = RegExp(r'^/([\d.]+):(\d{1,5})/([A-Z0-9]{12})$')
        .firstMatch(uri.path);
    if (match == null || !isPrivateAddress(match.group(1)!)) return null;
    return SyncLink(
      address: 'http://${match.group(1)}:${match.group(2)}',
      code: match.group(3)!,
    );
  }

  /// Address of the other device, without the code.
  final String address;

  /// One-time code, which is also the key.
  final String code;
}

/// The link the system opened the app with.
abstract interface class SyncLinks {
  /// Returns the link once; null when there is none.
  Future<String?> take();

  /// Calls [handler] when there is a new link to take.
  void listen(void Function()? handler);
}

/// [SyncLinks] over `MainActivity.kt`. There are none on other systems.
class DeviceSyncLinks implements SyncLinks {
  /// Creates the links.
  const new();

  static const _channel = MethodChannel('dev.streamora.streamora/sync_link');

  @override
  Future<String?> take() async {
    try {
      return await _channel.invokeMethod<String>('take');
    } on Object {
      return null;
    }
  }

  @override
  void listen(void Function()? handler) => _channel.setMethodCallHandler(
    handler == null
        ? null
        : (call) async {
            if (call.method == 'opened') handler();
          },
  );
}
