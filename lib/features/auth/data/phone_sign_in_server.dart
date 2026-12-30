import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:streamora/features/auth/data/phone_sign_in_cipher.dart';
import 'package:streamora/features/auth/data/phone_sign_in_page.dart';
import 'package:streamora/features/auth/domain/phone_sign_in.dart';

/// Serves the page for the phone in the home network, only at the address
/// the television has there. See [PhoneSignInStarter].
Future<PhoneSignInSession?> startPhoneSignIn({
  required PhoneAccountHandler onAccount,
  required void Function() onExpired,
  bool? m3u,
  Duration lifetime = const Duration(minutes: 10),
  Future<InternetAddress?> Function() findAddress = findHomeAddress,
}) async {
  try {
    final address = await findAddress();
    if (address == null) return null;
    return _PhoneSignInServer(
      await HttpServer.bind(address, 0),
      onAccount: onAccount,
      onExpired: onExpired,
      lifetime: lifetime,
      m3u: m3u,
    );
  } on SocketException {
    return null;
  }
}

/// Address of this device in the home network, or null without one.
Future<InternetAddress?> findHomeAddress() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  );
  final address = pickHomeAddress([
    for (final interface in interfaces)
      for (final address in interface.addresses)
        (interface.name, address.address),
  ]);
  return address == null ? null : InternetAddress(address);
}

/// Chooses the address of the home network among (interface, address)
/// pairs: a private one, on Wi-Fi or cable if possible, and never that of
/// a VPN, mobile data or the virtual machines of a computer.
String? pickHomeAddress(List<(String, String)> candidates) {
  final remote = RegExp(
    '^(tun|tap|ppp|wg|ipsec|rmnet|ccmni|pdp)|vpn|vethernet|virtual|vmware|wsl',
    caseSensitive: false,
  );
  final local = RegExp('^(wlan|eth|en|wl|wi-?fi)', caseSensitive: false);
  // The host side of a virtual network ends in .1, like a router.
  int rank((String, String) candidate) =>
      (candidate.$2.endsWith('.1') ? 2 : 0) +
      (local.hasMatch(candidate.$1) ? 0 : 1);
  (String, String)? best;
  for (final candidate in candidates) {
    final (name, address) = candidate;
    if (!isPrivateAddress(address) || remote.hasMatch(name)) continue;
    if (best == null || rank(candidate) < rank(best)) best = candidate;
  }
  return best?.$2;
}

/// Whether [address] is an IPv4 address of a home network.
bool isPrivateAddress(String address) =>
    InternetAddress.tryParse(address)?.type == InternetAddressType.IPv4 &&
    RegExp(r'^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)').hasMatch(address);

/// Twelve characters that are not mistaken for one another.
String newPhoneCode() {
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  final random = Random.secure();
  return [
    for (var i = 0; i < 12; i++) alphabet[random.nextInt(alphabet.length)],
  ].join();
}

class _PhoneSignInServer implements PhoneSignInSession {
  new(
    this._server, {
    required this.onAccount,
    required this.onExpired,
    required Duration lifetime,
    this.m3u,
  }) {
    // Read now: a closed server no longer knows its address.
    address = 'http://${_server.address.address}:${_server.port}';
    _expiry = Timer(lifetime, () {
      unawaited(close());
      onExpired();
    });
    _server.listen((request) => unawaited(_handle(request)));
  }

  static const int _maxBodyBytes = 32 * 1024;
  static const int _maxReadBytes = 1024 * 1024;

  final HttpServer _server;
  final PhoneAccountHandler onAccount;
  final void Function() onExpired;
  final bool? m3u;
  final String _code = newPhoneCode();
  late final Timer _expiry;
  bool _busy = false;

  @override
  late final String address;

  @override
  String get code => [
    _code.substring(0, 4),
    _code.substring(4, 8),
    _code.substring(8),
  ].join('-');

  // Without force, an answer on its way still reaches the phone.
  @override
  Future<void> close() async {
    _expiry.cancel();
    await _server.close();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final (status, error) = switch ((request.method, request.uri.path)) {
        ('GET', '/') => (HttpStatus.ok, null),
        ('POST', '/account') => await _receive(request),
        _ => (HttpStatus.notFound, ''),
      };
      final page = request.method == 'GET' && status == HttpStatus.ok;
      final response = request.response
        ..statusCode = status
        ..persistentConnection = false
        ..headers.contentType = page ? ContentType.html : ContentType.json
        ..headers.set('Cache-Control', 'no-store')
        ..headers.set('Referrer-Policy', 'no-referrer')
        ..headers.set('X-Content-Type-Options', 'nosniff')
        ..headers.set('Content-Security-Policy', phoneSignInPolicy)
        ..write(
          page ? phoneSignInPage(m3u: m3u) : jsonEncode({'error': ?error}),
        );
      await response.close();
    } on Object {
      // The phone went away: it can send the account again.
    }
  }

  /// Returns the status and what is wrong, or null when it was accepted.
  Future<(int, String?)> _receive(HttpRequest request) async {
    final body = await _read(request);
    if (body == null) {
      return (
        HttpStatus.requestEntityTooLarge,
        'Los datos son demasiado largos.',
      );
    }
    final text = openSealed(_code, body);
    if (text == null) {
      return (
        HttpStatus.forbidden,
        'El código no es correcto. Escribe el que muestra la tele.',
      );
    }
    if (_busy) {
      return (HttpStatus.conflict, 'La tele ya está comprobando una cuenta.');
    }
    final account = _parse(text);
    if (account == null) {
      return (HttpStatus.unprocessableEntity, 'Faltan datos de la cuenta.');
    }
    _busy = true;
    try {
      final error = await onAccount(account);
      if (error != null) return (HttpStatus.unprocessableEntity, error);
      await close();
      return (HttpStatus.ok, null);
    } finally {
      _busy = false;
    }
  }

  /// Reads the body, or returns null when it is too large.
  Future<String?> _read(HttpRequest request) async {
    final bytes = <int>[];
    var length = 0;
    await for (final chunk in request.timeout(const Duration(seconds: 15))) {
      length += chunk.length;
      if (length > _maxReadBytes) return null;
      // The rest is read, not kept, or the phone would miss the answer.
      if (length <= _maxBodyBytes) bytes.addAll(chunk);
    }
    return length > _maxBodyBytes
        ? null
        : utf8.decode(bytes, allowMalformed: true);
  }

  PhoneAccount? _parse(String text) {
    try {
      final account = switch (jsonDecode(text)) {
        {
          'kind': 'xtream',
          'server': final String server,
          'username': final String username,
          'password': final String password,
        }
            when server.trim().isNotEmpty &&
                username.trim().isNotEmpty &&
                password.isNotEmpty =>
          PhoneAccount.xtream(
            server: server,
            username: username,
            password: password,
          ),
        {
          'kind': 'm3u',
          'playlistUrl': final String url,
          'epgUrl': final String epg,
        }
            when url.trim().isNotEmpty =>
          PhoneAccount.m3u(playlistUrl: url, epgUrl: epg),
        _ => null,
      };
      return m3u != null && account?.m3u != m3u ? null : account;
    } on FormatException {
      return null;
    }
  }
}
