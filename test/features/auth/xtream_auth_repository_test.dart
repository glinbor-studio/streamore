import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

import 'fakes.dart';

void main() {
  const credentials = Credentials(
    server: 'http://fake.test',
    username: 'user',
    password: 'pass',
  );

  late FakeCredentialStore store;

  setUp(() => store = FakeCredentialStore());

  test('login stores credentials when the checker accepts them', () async {
    final repo = XtreamAuthRepository(store: store, checker: (_) async {});
    final session = await repo.login(credentials);
    expect(session, isA<XtreamSession>());
    expect(store.stored, credentials);
  });

  test('login stores nothing when the checker fails', () async {
    final repo = XtreamAuthRepository(
      store: store,
      checker: (_) async =>
          throw const AuthFailure(AuthFailureType.unauthorized),
    );
    await expectLater(
      repo.login(credentials),
      throwsA(
        isA<AuthFailure>().having(
          (f) => f.type,
          'type',
          AuthFailureType.unauthorized,
        ),
      ),
    );
    expect(store.stored, isNull);
  });

  test('restore returns a session for stored valid credentials', () async {
    store.stored = credentials;
    final repo = XtreamAuthRepository(store: store, checker: (_) async {});
    expect(await repo.restore(), isA<XtreamSession>());
  });

  test('restore returns null without credentials', () async {
    final repo = XtreamAuthRepository(store: store, checker: (_) async {});
    expect(await repo.restore(), isNull);
  });

  test('restore does not ask the server; verify does', () async {
    store.stored = credentials;
    final repo = XtreamAuthRepository(
      store: store,
      checker: (_) async => throw const AuthFailure(AuthFailureType.network),
    );
    final session = await repo.restore();
    expect(session, isA<XtreamSession>());
    await expectLater(repo.verify(session!), throwsA(isA<AuthFailure>()));
  });

  test('demo persists nothing and logout clears credentials', () async {
    final repo = XtreamAuthRepository(store: store, checker: (_) async {});
    expect(repo.startDemo(), isA<DemoSession>());
    expect(store.stored, isNull);

    store.stored = credentials;
    await repo.logout();
    expect(store.stored, isNull);
  });

  group('M3U', () {
    const source = M3uSource(
      playlistUrl: 'https://example.com/list.m3u?token=secret',
      epgUrl: 'https://example.com/guide.xml',
    );

    test('login validates first and stores the source', () async {
      M3uSource? validated;
      final repo = XtreamAuthRepository(
        store: store,
        checker: (_) async {},
        validateM3u: (s) async => validated = s,
      );
      final session = await repo.loginM3u(source);
      expect(session, isA<M3uSession>());
      expect(validated, source);
      expect(store.storedM3u, source);
      expect(store.stored, isNull);
    });

    test('a failed validation stores nothing', () async {
      final repo = XtreamAuthRepository(
        store: store,
        checker: (_) async {},
        validateM3u: (_) async =>
            throw const AuthFailure(AuthFailureType.invalidPlaylist),
      );
      await expectLater(repo.loginM3u(source), throwsA(isA<AuthFailure>()));
      expect(store.storedM3u, isNull);
    });

    test('restore returns the stored source without network', () async {
      store.storedM3u = source;
      final repo = XtreamAuthRepository(
        store: store,
        checker: (_) async => throw StateError('must not be called'),
      );
      final session = await repo.restore();
      expect(session, isA<M3uSession>());
      expect((session! as M3uSession).source, source);
    });

    test('logout clears the stored source and it never prints urls', () async {
      store.storedM3u = source;
      final repo = XtreamAuthRepository(store: store, checker: (_) async {});
      await repo.logout();
      expect(store.storedM3u, isNull);
      expect(source.toString(), isNot(contains('secret')));
    });

    test('an Xtream login replaces a stored M3U source', () async {
      store.storedM3u = source;
      final repo = XtreamAuthRepository(store: store, checker: (_) async {});
      await repo.login(credentials);
      expect(store.stored, credentials);
      expect(store.storedM3u, isNull);
    });
  });

  test('credentials never print the password', () {
    expect(credentials.toString(), isNot(contains('pass')));
  });
}
