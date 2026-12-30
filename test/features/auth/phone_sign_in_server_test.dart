import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/auth/data/phone_sign_in_cipher.dart';
import 'package:streamora/features/auth/data/phone_sign_in_server.dart';
import 'package:streamora/features/auth/domain/phone_sign_in.dart';

import 'phone_sign_in_fakes.dart';

const _xtream = {
  'kind': 'xtream',
  'server': 'example.com:8080',
  'username': 'usuario',
  'password': 'contraseña',
};

void main() {
  late List<PhoneAccount> received;
  late Future<String?> Function(PhoneAccount) answer;
  late int expirations;
  PhoneSignInSession? session;

  setUp(() {
    received = [];
    answer = (_) async => null;
    expirations = 0;
  });
  tearDown(() => session?.close());

  Future<PhoneSignInSession> open({
    bool? m3u,
    Duration lifetime = const Duration(minutes: 1),
  }) async {
    session = await startPhoneSignIn(
      onAccount: (account) async {
        received.add(account);
        return await answer(account);
      },
      onExpired: () => expirations++,
      m3u: m3u,
      lifetime: lifetime,
      findAddress: () async => InternetAddress.loopbackIPv4,
    );
    return session!;
  }

  Future<(int, String, HttpHeaders)> request(
    String method,
    String path, [
    String? body,
  ]) async {
    final client = HttpClient();
    try {
      final request = await client.openUrl(
        method,
        Uri.parse('${session!.address}$path'),
      );
      if (body != null) request.add(utf8.encode(body));
      final response = await request.close();
      return (
        response.statusCode,
        await utf8.decodeStream(response),
        response.headers,
      );
    } finally {
      client.close();
    }
  }

  String sealed(Map<String, Object?> account) =>
      sealForTest(session!.code.replaceAll('-', ''), account);

  test('serves the page without keeping it or loading anything else', () async {
    await open();
    final (status, body, headers) = await request('GET', '/');
    expect(status, 200);
    expect(body, contains('Streamore'));
    expect(body, isNot(contains(session!.code)));
    expect(headers.value('cache-control'), 'no-store');
    expect(headers.value('referrer-policy'), 'no-referrer');
    expect(
      headers.value('content-security-policy'),
      startsWith("default-src 'none'"),
    );
    expect((await request('GET', '/other')).$1, 404);
    expect((await request('GET', '/account')).$1, 404);
  });

  test('receives an Xtream account', () async {
    await open();
    final (status, _, _) = await request('POST', '/account', sealed(_xtream));
    expect(status, 200);
    expect(received.single.m3u, isFalse);
    expect(received.single.server, 'example.com:8080');
    expect(received.single.username, 'usuario');
    expect(received.single.password, 'contraseña');
  });

  test('receives an M3U playlist', () async {
    await open();
    final (status, _, _) = await request(
      'POST',
      '/account',
      sealed({
        'kind': 'm3u',
        'playlistUrl': 'https://example.com/lista.m3u',
        'epgUrl': '',
      }),
    );
    expect(status, 200);
    expect(received.single.m3u, isTrue);
    expect(received.single.playlistUrl, 'https://example.com/lista.m3u');
  });

  test('refuses another code, plain data and changed data', () async {
    await open();
    final changed = jsonDecode(sealed(_xtream)) as Map<String, Object?>;
    final data = base64Decode(changed['data']! as String);
    data[0] ^= 1;
    changed['data'] = base64Encode(data);
    for (final body in [
      sealForTest('ZZZZZZZZZZZZ', _xtream),
      jsonEncode(_xtream),
      jsonEncode(changed),
      'not json',
      '',
    ]) {
      expect((await request('POST', '/account', body)).$1, 403, reason: body);
    }
    expect(received, isEmpty);
  });

  test('refuses a body that is too large', () async {
    await open();
    final (status, _, _) = await request('POST', '/account', 'a' * 40000);
    expect(status, 413);
    expect(received, isEmpty);
  });

  test('asks for the missing fields', () async {
    await open();
    for (final account in [
      {..._xtream, 'password': ''},
      {..._xtream, 'server': 7},
      {'kind': 'm3u'},
      {'kind': 'other'},
    ]) {
      final (status, body, _) = await request(
        'POST',
        '/account',
        sealed(account),
      );
      expect(status, 422);
      expect(body, contains('error'));
    }
    expect(received, isEmpty);
  });

  test('refuses the other kind of account when editing one', () async {
    await open(m3u: true);
    expect((await request('GET', '/')).$2, contains('data-only="m3u"'));
    expect((await request('POST', '/account', sealed(_xtream))).$1, 422);
    expect(received, isEmpty);
  });

  test('a rejected account can be corrected with the same code', () async {
    await open();
    answer = (account) async =>
        account.password == 'contraseña' ? 'Datos incorrectos.' : null;
    final (status, body, _) = await request(
      'POST',
      '/account',
      sealed(_xtream),
    );
    expect(status, 422);
    expect(jsonDecode(body), {'error': 'Datos incorrectos.'});
    final corrected = sealed({..._xtream, 'password': 'buena'});
    expect((await request('POST', '/account', corrected)).$1, 200);
    expect(received, hasLength(2));
  });

  test('checks one account at a time', () async {
    await open();
    final gate = Completer<String?>();
    answer = (_) => gate.future;
    final first = request('POST', '/account', sealed(_xtream));
    while (received.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect((await request('POST', '/account', sealed(_xtream))).$1, 409);
    gate.complete(null);
    expect((await first).$1, 200);
    expect(received, hasLength(1));
  });

  test('the code works only once, and the page goes away with it', () async {
    await open();
    expect((await request('POST', '/account', sealed(_xtream))).$1, 200);
    await expectLater(
      request('POST', '/account', sealed(_xtream)),
      throwsA(isA<SocketException>()),
    );
    expect(received, hasLength(1));
    expect(expirations, 0);
  });

  test('the phone gets the answer although the screen closes first', () async {
    await open();
    answer = (_) async {
      await session!.close();
      return null;
    };
    expect((await request('POST', '/account', sealed(_xtream))).$1, 200);
  });

  test('stops when closed', () async {
    await open();
    await session!.close();
    await expectLater(request('GET', '/'), throwsA(isA<SocketException>()));
    expect(expirations, 0);
  });

  test('stops when the code expires', () async {
    await open(lifetime: const Duration(milliseconds: 30));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await expectLater(request('GET', '/'), throwsA(isA<SocketException>()));
    expect(expirations, 1);
  });

  test('does not start without a home network', () async {
    final none = await startPhoneSignIn(
      onAccount: (_) async => null,
      onExpired: () {},
      findAddress: () async => null,
    );
    expect(none, isNull);
  });

  test('every page has its own code', () async {
    final first = (await open()).code;
    await session!.close();
    expect((await open()).code, isNot(first));
    expect(first, matches(RegExp(r'^\w{4}-\w{4}-\w{4}$')));
  });

  test('picks the address of the home network', () {
    expect(
      pickHomeAddress([
        ('lo', '127.0.0.1'),
        ('tun0', '10.8.0.2'),
        ('wlan0', '192.168.1.20'),
      ]),
      '192.168.1.20',
    );
    expect(
      pickHomeAddress([('xx0', '172.20.1.4'), ('eth0', '10.0.0.5')]),
      '10.0.0.5',
    );
    expect(pickHomeAddress([('xx0', '172.20.1.4')]), '172.20.1.4');
    expect(
      pickHomeAddress([
        ('lo', '127.0.0.1'),
        ('wlan0', '169.254.3.4'),
        ('rmnet0', '10.1.2.3'),
        ('eth0', '172.32.0.1'),
        ('wlan1', '8.8.8.8'),
      ]),
      isNull,
    );
  });

  test('picks the address of the home network on Windows', () {
    expect(
      pickHomeAddress([
        ('vEthernet (WSL)', '172.28.0.1'),
        ('VirtualBox Host-Only Network', '192.168.56.1'),
        ('OpenVPN TAP-Windows6', '10.8.0.6'),
        ('Ethernet 3', '192.168.99.1'),
        ('Wi-Fi', '192.168.1.33'),
      ]),
      '192.168.1.33',
    );
    expect(
      pickHomeAddress([
        ('Conexión de red', '10.0.0.8'),
        ('Ethernet', '10.0.0.9'),
      ]),
      '10.0.0.9',
    );
  });

  test('opens what the app seals, each time different', () {
    const text = '{"title":"película larga, más de un bloque de cifrado ✓"}';
    final first = seal('ABCDEFGHJKMN', text);
    expect(openSealed('ABCDEFGHJKMN', first), text);
    expect(openSealed('ABCDEFGHJKMZ', first), isNull);
    expect(seal('ABCDEFGHJKMN', text), isNot(first));
  });

  test('opens what the script of the page seals', () async {
    const text = '{"password":"contraseña muy larga, más de un bloque ✓"}';
    final script =
        '$phoneSignInCipherScript\n'
        'console.log(seal("ABCDEFGHJKMN", ${jsonEncode(text)}))';
    final ProcessResult result;
    try {
      result = await Process.run('node', ['-e', script]);
    } on ProcessException {
      markTestSkipped('node is not installed');
      return;
    }
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final body = '${result.stdout}'.trim();
    expect(openSealed('ABCDEFGHJKMN', body), text);
    expect(openSealed('ABCDEFGHJKMZ', body), isNull);
  });
}
