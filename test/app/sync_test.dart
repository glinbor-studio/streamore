import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/sync_client.dart';
import 'package:streamora/app/sync_host.dart';
import 'package:streamora/app/sync_link.dart';
import 'package:streamora/features/auth/data/phone_sign_in_cipher.dart';

const _account = 'xtream-1';
const _tv = BackupData(watched: {'movie:1'});
const _phone = BackupData(watched: {'movie:2'});

Backup _copy(BackupData data, {String account = _account}) =>
    Backup(accountKey: account, createdAt: DateTime.utc(2026), data: data);

Matcher _fails(SyncProblem problem) =>
    throwsA(isA<SyncException>().having((e) => e.problem, 'problem', problem));

void main() {
  late List<BackupData> restored;
  late List<String> events;
  late Future<void> Function() onRestore;
  SyncHostSession? session;

  setUp(() {
    restored = [];
    events = [];
    onRestore = () async {};
  });
  tearDown(() => session?.close());

  Future<SyncLink> open({
    Duration lifetime = const Duration(minutes: 1),
  }) async {
    session = await startSyncHost(
      SyncHostEvents(
        device: SyncDevice.tv,
        accountKey: _account,
        load: () async => _copy(_tv),
        restore: (data) async {
          await onRestore();
          restored.add(data);
        },
        onConnected: () => events.add('connected'),
        onDone: () => events.add('done'),
        onExpired: () => events.add('expired'),
      ),
      lifetime: lifetime,
      findAddress: () async => InternetAddress.loopbackIPv4,
    );
    final [address, code] = session!.link.split('/#');
    return SyncLink(address: address, code: code);
  }

  Future<(int, String, HttpHeaders)> request(
    String method,
    String url, [
    String? body,
  ]) async {
    final client = HttpClient();
    try {
      final request = await client.openUrl(method, Uri.parse(url));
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

  test('the phone reads the other device and leaves its data there', () async {
    final client = NetworkSyncClient(await open());
    final (device, data) = await client.read(_account);
    expect(device, SyncDevice.tv);
    expect(data.watched, {'movie:1'});
    expect(events, ['connected']);
    expect(restored, isEmpty);

    await client.finish(_account, _copy(_phone));
    expect(restored.single.watched, {'movie:2'});
    expect(events, ['connected', 'done']);
  });

  test('the phone can finish without changing the other device', () async {
    final client = NetworkSyncClient(await open());
    await client.finish(_account, null);
    expect(restored, isEmpty);
    expect(events, ['done']);
  });

  test('the code works only once', () async {
    final client = NetworkSyncClient(await open());
    await client.finish(_account, _copy(_phone));
    await expectLater(client.read(_account), _fails(SyncProblem.unreachable));
    expect(restored, hasLength(1));
  });

  test('a phone with another code gets and changes nothing', () async {
    final link = await open();
    final client = NetworkSyncClient(
      SyncLink(address: link.address, code: 'ZZZZZZZZZZZZ'),
    );
    await expectLater(client.read(_account), _fails(SyncProblem.wrongCode));
    await expectLater(
      client.finish(_account, _copy(_phone)),
      _fails(SyncProblem.wrongCode),
    );
    final (status, body, _) = await request(
      'POST',
      '${link.address}/sync',
      jsonEncode({'op': 'read', 'account': _account}),
    );
    expect((status, body), (403, ''));
    expect(events, isEmpty);
    expect(restored, isEmpty);
  });

  test('a phone with another account gets and changes nothing', () async {
    final client = NetworkSyncClient(await open());
    await expectLater(client.read('other'), _fails(SyncProblem.otherAccount));
    await expectLater(
      client.finish('other', _copy(_phone, account: 'other')),
      _fails(SyncProblem.otherAccount),
    );
    await expectLater(
      client.finish(_account, _copy(_phone, account: 'other')),
      _fails(SyncProblem.otherAccount),
    );
    expect(events, isEmpty);
    expect(restored, isEmpty);
  });

  test('a failure in the other device can be tried again', () async {
    final client = NetworkSyncClient(await open());
    onRestore = () async => throw StateError('disk full');
    await expectLater(
      client.finish(_account, _copy(_phone)),
      _fails(SyncProblem.failed),
    );
    expect(events, isEmpty);
    onRestore = () async {};
    await client.finish(_account, _copy(_phone));
    expect(events, ['done']);
  });

  test('is unsure when the connection is lost after sending', () async {
    final gate = Completer<void>();
    final client = NetworkSyncClient(
      await open(),
      timeout: const Duration(milliseconds: 600),
    );
    onRestore = () => gate.future;
    await expectLater(
      client.finish(_account, _copy(_phone)),
      _fails(SyncProblem.unknown),
    );
    gate.complete();
  });

  test('tells which app has to be updated', () async {
    final link = await open();
    final later = jsonDecode(utf8.decode(_copy(_phone).encode())) as Map;
    later['version'] = backupVersion + 1;
    final (_, body, _) = await request(
      'POST',
      '${link.address}/sync',
      seal(
        link.code,
        jsonEncode({
          'op': 'finish',
          'account': _account,
          'backup': jsonEncode(later),
        }),
      ),
    );
    expect(await openSync(link.code, body), {'error': 'version'});
    expect(restored, isEmpty);
  });

  test('an old answer sent again is not taken for good', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final link = SyncLink(
      address: 'http://127.0.0.1:${server.port}',
      code: 'ABCDEFGHJKMN',
    );
    server.listen((request) async {
      await request.drain<void>();
      request.response.write(seal(link.code, jsonEncode({'op': 'data'})));
      await request.response.close();
    });
    await expectLater(
      NetworkSyncClient(link).finish(_account, _copy(_phone)),
      _fails(SyncProblem.unknown),
    );
  });

  test('nothing travels in the clear', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final sent = Completer<String>();
    server.listen((request) async {
      sent.complete(await utf8.decodeStream(request));
      request.response.statusCode = 500;
      await request.response.close();
    });
    final link = SyncLink(
      address: 'http://127.0.0.1:${server.port}',
      code: 'ABCDEFGHJKMN',
    );
    await expectLater(
      NetworkSyncClient(link).finish(_account, _copy(_phone)),
      _fails(SyncProblem.failed),
    );
    final body = await sent.future;
    for (final secret in ['movie', _account, link.code]) {
      expect(body, isNot(contains(secret)));
    }
  });

  test('refuses a message that is too large', () async {
    final link = await open();
    final (status, _, _) = await request(
      'POST',
      '${link.address}/sync',
      'a' * (maxSyncMessageBytes + 1),
    );
    expect(status, 413);
  });

  test('stops when closed and when the code expires', () async {
    final closed = await open();
    await session!.close();
    await expectLater(
      NetworkSyncClient(closed).read(_account),
      _fails(SyncProblem.unreachable),
    );
    expect(events, isEmpty);

    final expired = await open(lifetime: const Duration(milliseconds: 30));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await expectLater(
      NetworkSyncClient(expired).read(_account),
      _fails(SyncProblem.unreachable),
    );
    expect(events, ['expired']);
  });

  test('the page does not hold the code and loads nothing else', () async {
    final link = await open();
    final (status, body, headers) = await request('GET', '${link.address}/');
    expect(status, 200);
    expect(body, contains('Sincronizar con la tele'));
    expect(body, isNot(contains(link.code)));
    expect(headers.value('cache-control'), 'no-store');
    expect(headers.value('referrer-policy'), 'no-referrer');
    expect(
      headers.value('content-security-policy'),
      startsWith("default-src 'none'"),
    );
    expect((await request('GET', '${link.address}/sync')).$1, 404);
  });

  test('the button of the page opens a link the app understands', () async {
    final link = await open();
    final (_, body, _) = await request('GET', '${link.address}/');
    final script = RegExp(
      '<script>(.*)</script>',
      dotAll: true,
    ).firstMatch(body)!.group(1)!;
    final host = link.address.replaceFirst('http://', '');
    Future<String> run(String hash) async {
      final program =
          """
const link = {}, other = {};
const location = {
  hash: ${jsonEncode(hash)}, host: ${jsonEncode(host)}, pathname: '/',
};
const history = { replaceState() {} };
const document = { querySelector: name => name === 'a' ? link : other };
$script
console.log(JSON.stringify(link));
""";
      final result = await Process.run('node', ['-e', program]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      return '${result.stdout}'.trim();
    }

    final String good;
    try {
      good = await run('#${link.code}');
    } on ProcessException {
      markTestSkipped('node is not installed');
      return;
    }
    expect(jsonDecode(good), {
      'href':
          'intent://sync/$host/${link.code}#Intent;scheme=streamore;'
          'package=dev.streamora.streamora;end',
    });
    for (final bad in ['', '#short', '#ABCDEFGHJKM;', '#abcdefghjkmn']) {
      expect(jsonDecode(await run(bad)), {'hidden': true}, reason: bad);
    }
  });

  group('the link', () {
    test('leads to the other device', () {
      final link = SyncLink.parse(
        'streamore://sync/192.168.1.40:43211/ABCDEFGHJKMN',
      )!;
      expect(link.address, 'http://192.168.1.40:43211');
      expect(link.code, 'ABCDEFGHJKMN');
    });

    test('is refused outside the home network or malformed', () {
      for (final link in [
        '',
        'https://sync/192.168.1.40:43211/ABCDEFGHJKMN',
        'streamore://other/192.168.1.40:43211/ABCDEFGHJKMN',
        'streamore://sync/8.8.8.8:43211/ABCDEFGHJKMN',
        'streamore://sync/127.0.0.1:43211/ABCDEFGHJKMN',
        'streamore://sync/192.168.1.40.example.com:80/ABCDEFGHJKMN',
        'streamore://sync/192.168.1:80/ABCDEFGHJKMN',
        'streamore://sync/192.168.1.999:80/ABCDEFGHJKMN',
        'streamore://sync/192.168.1.40/ABCDEFGHJKMN',
        'streamore://sync/192.168.1.40:43211/abc',
        'streamore://sync/192.168.1.40:43211/ABCDEFGHJKMN/x',
      ]) {
        expect(SyncLink.parse(link), isNull, reason: link);
      }
    });
  });
}
