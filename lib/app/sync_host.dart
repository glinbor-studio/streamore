import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:streamora/app/backup.dart';
import 'package:streamora/features/auth/data/phone_sign_in_cipher.dart';
import 'package:streamora/features/auth/data/phone_sign_in_page.dart';
import 'package:streamora/features/auth/data/phone_sign_in_server.dart';

/// Device that shows the code.
enum SyncDevice {
  /// A television.
  tv('Tele', 'la tele', 'de la tele', 'a la tele'),

  /// A Windows computer.
  pc('PC', 'el PC', 'del PC', 'al PC');

  new(this.title, this.the, this.fromThe, this.toThe);

  /// Name alone, for a column.
  final String title;

  /// Name with its article.
  final String the;

  /// As the origin of the data.
  final String fromThe;

  /// As the destination of the data.
  final String toThe;
}

/// Largest message accepted: a copy of the largest size, sealed.
const int maxSyncMessageBytes = maxBackupBytes * 3 ~/ 2;

/// Seals [message] without stopping the screen.
Future<String> sealSync(String code, Map<String, Object?> message) =>
    Isolate.run(() => seal(code, jsonEncode(message)));

/// Opens a sealed message; null when the code is another one.
Future<Map<String, Object?>?> openSync(String code, String body) =>
    Isolate.run(() {
      final text = openSealed(code, body);
      return text == null ? null : jsonDecode(text) as Map<String, Object?>;
    });

/// Opens the sync for the phone; null when there is no home network.
typedef SyncHostStarter = Future<SyncHostSession?> Function(SyncHostEvents);

/// What the device that shows the code offers and wants to know.
class SyncHostEvents {
  /// Creates the events.
  const new({
    required this.device,
    required this.accountKey,
    required this.load,
    required this.restore,
    required this.onConnected,
    required this.onDone,
    required this.onExpired,
  });

  /// This device.
  final SyncDevice device;

  /// Account in use here: only a phone with the same one gets the data.
  final String accountKey;

  /// Reads the data of this device.
  final Future<Backup> Function() load;

  /// Replaces the data of this device.
  final Future<void> Function(BackupData data) restore;

  /// The phone has read the data.
  final void Function() onConnected;

  /// The sync is over.
  final void Function() onDone;

  /// The code is no longer valid.
  final void Function() onExpired;
}

/// A sync open in the home network, waiting for the phone.
abstract interface class SyncHostSession {
  /// Address of the page for the phone, with the code.
  String get link;

  /// Closes it.
  Future<void> close();
}

/// Waits for the phone in the home network. See [SyncHostStarter].
Future<SyncHostSession?> startSyncHost(
  SyncHostEvents events, {
  Duration lifetime = const Duration(minutes: 10),
  Future<InternetAddress?> Function() findAddress = findHomeAddress,
}) async {
  try {
    final address = await findAddress();
    if (address == null) return null;
    return _SyncServer(await HttpServer.bind(address, 0), events, lifetime);
  } on SocketException {
    return null;
  }
}

class _SyncServer implements SyncHostSession {
  new(this._server, this._events, Duration lifetime) {
    // Read now: a closed server no longer knows its address.
    link = 'http://${_server.address.address}:${_server.port}/#$_code';
    _expiry = Timer(lifetime, () {
      unawaited(close());
      _events.onExpired();
    });
    _server.listen((request) => unawaited(_handle(request)));
  }

  final HttpServer _server;
  final SyncHostEvents _events;
  final String _code = newPhoneCode();
  late final Timer _expiry;
  bool _busy = false;

  @override
  late final String link;

  // Without force, an answer on its way still reaches the phone.
  @override
  Future<void> close() async {
    _expiry.cancel();
    await _server.close();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final page = request.method == 'GET' && request.uri.path == '/';
      final (status, body) = switch ((request.method, request.uri.path)) {
        ('GET', '/') => (HttpStatus.ok, _page(_events.device)),
        ('POST', '/sync') => await _receive(request),
        _ => (HttpStatus.notFound, ''),
      };
      final response = request.response
        ..statusCode = status
        ..persistentConnection = false
        ..headers.contentType = page ? ContentType.html : ContentType.json
        ..headers.set('Cache-Control', 'no-store')
        ..headers.set('Referrer-Policy', 'no-referrer')
        ..headers.set('X-Content-Type-Options', 'nosniff')
        ..headers.set('Content-Security-Policy', _policy)
        ..write(body);
      await response.close();
    } on Object {
      // The phone went away: it can try again with the same code.
    }
  }

  Future<(int, String)> _receive(HttpRequest request) async {
    final body = await _read(request);
    if (body == null) return (HttpStatus.requestEntityTooLarge, '');
    final message = await openSync(_code, body);
    if (message == null) return (HttpStatus.forbidden, '');
    if (_busy) return (HttpStatus.conflict, '');
    _busy = true;
    try {
      return (HttpStatus.ok, await sealSync(_code, await _answer(message)));
    } finally {
      _busy = false;
    }
  }

  Future<Map<String, Object?>> _answer(Map<String, Object?> message) async {
    if (message['account'] != _events.accountKey) return {'error': 'account'};
    try {
      switch (message) {
        case {'op': 'read'}:
          final backup = await _events.load();
          _events.onConnected();
          return {
            'op': 'data',
            'device': _events.device.name,
            'backup': utf8.decode(backup.encode()),
          };
        case {'op': 'finish', 'backup': final String? text}:
          if (text != null) {
            final backup = Backup.decode(utf8.encode(text));
            if (backup.accountKey != _events.accountKey) {
              return {'error': 'account'};
            }
            await _events.restore(backup.data);
          }
          await close();
          _events.onDone();
          return {'op': 'done'};
      }
    } on BackupException catch (error) {
      if (error.problem == BackupProblem.newerVersion) {
        return {'error': 'version'};
      }
    } on Object {
      // Reported below: the data here has not changed.
    }
    return {'error': 'failed'};
  }

  /// Reads the body, or returns null when it is too large.
  Future<String?> _read(HttpRequest request) async {
    final bytes = BytesBuilder(copy: false);
    var length = 0;
    await for (final chunk in request.timeout(const Duration(seconds: 15))) {
      length += chunk.length;
      if (length > maxSyncMessageBytes * 2) return null;
      // The rest is read, not kept, or the phone would miss the answer.
      if (length <= maxSyncMessageBytes) bytes.add(chunk);
    }
    return length > maxSyncMessageBytes
        ? null
        : utf8.decode(bytes.takeBytes(), allowMalformed: true);
  }
}

const _style =
    '''
$phonePageStyle
a { display: block; padding: 14px; border-radius: 10px; background: #f7f7f7; color: #060606; font-weight: 700; text-align: center; text-decoration: none; }
small { display: block; margin-top: 24px; color: #a9a9b0; font-size: 14px; }
''';

// The code goes in the part of the address that the browser never sends.
const _script = r'''
const code = location.hash.slice(1);
history.replaceState(null, '', location.pathname);
if (/^[A-Z0-9]{12}$/.test(code)) {
  document.querySelector('a').href = 'intent://sync/' + location.host + '/' + code +
    '#Intent;scheme=streamore;package=dev.streamora.streamora;end';
} else {
  document.querySelector('a').hidden = true;
  document.querySelector('p').textContent = 'Vuelve a escanear el código para seguir.';
  document.querySelector('small').hidden = true;
}
''';

final String _policy = phonePagePolicy(style: _style, script: _script);

String _page(SyncDevice device) =>
    '''
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Streamore</title>
<style>$_style</style>
</head>
<body>
<main>
<h1>Sincronizar con ${device.the}</h1>
<p>Elige en la app qué quieres pasar. Los datos van cifrados y directos, sin pasar por ningún servidor nuestro.</p>
<a>Abrir en Streamore</a>
<small>¿No se abre? Comprueba que tienes la última versión de Streamore en este móvil.</small>
</main>
<script>$_script</script>
</body>
</html>
''';
