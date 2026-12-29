import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/main.dart';

import 'fakes.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required XtreamAuthRepository repo,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        imageCacheClearerProvider.overrideWithValue(() async {}),
        progressRepositoryProvider.overrideWithValue(
          PrefsProgressRepository(
            reader: Future.value,
            writer: (_) => Future.value(),
          ),
        ),
        authRepositoryProvider.overrideWithValue(repo),
        catalogRepositoryProvider.overrideWithValue(
          DemoCatalogRepository(
            () => Future.syncValue(
              File('assets/demo/demo.json').readAsStringSync(),
            ),
          ),
        ),
      ],
      child: const StreamoraApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows validation errors and does not call the server', (
    tester,
  ) async {
    var calls = 0;
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(
        store: FakeCredentialStore(),
        checker: (_) async => calls++,
      ),
    );

    await tester.tap(find.byKey(const Key('login')));
    await tester.pump();

    expect(find.text('Obligatorio'), findsNWidgets(3));
    expect(calls, 0);
  });

  testWidgets('wrong credentials show an error and stay on login', (
    tester,
  ) async {
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(
        store: FakeCredentialStore(),
        checker: (_) async =>
            throw const AuthFailure(AuthFailureType.unauthorized),
      ),
    );

    await tester.enterText(find.byKey(const Key('server')), 'fake.test');
    await tester.enterText(find.byKey(const Key('username')), 'user');
    await tester.enterText(find.byKey(const Key('password')), 'pass');
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();

    expect(find.text('Usuario o contraseña incorrectos.'), findsOneWidget);
    expect(find.byKey(const Key('login')), findsOneWidget);
  });

  testWidgets('valid credentials open home, logout returns to login', (
    tester,
  ) async {
    final store = FakeCredentialStore();
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(store: store, checker: (_) async {}),
    );

    await tester.enterText(find.byKey(const Key('server')), 'fake.test');
    await tester.enterText(find.byKey(const Key('username')), 'user');
    await tester.enterText(find.byKey(const Key('password')), 'pass');
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();

    expect(store.stored?.server, 'http://fake.test');

    // On phones sign-out sits in the account menu; wide windows keep it at
    // the foot of the side rail.
    Future<void> openLogout() async {
      final menu = find.byKey(const Key('profile-menu'));
      if (menu.evaluate().isNotEmpty) {
        await tester.tap(menu);
        await tester.pumpAndSettle();
      }
      // The rail scrolls on a window this short.
      await tester.ensureVisible(find.byKey(const Key('logout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout')));
      await tester.pumpAndSettle();
    }

    await openLogout();

    // One tap must not wipe the account: it asks first and says what goes.
    expect(find.text('¿Cerrar sesión?'), findsOneWidget);
    expect(find.textContaining('descargas'), findsOneWidget);
    expect(store.stored, isNotNull);

    await tester.tap(find.byKey(const Key('logout-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('¿Cerrar sesión?'), findsNothing);
    expect(store.stored, isNotNull);

    await openLogout();
    await tester.tap(find.byKey(const Key('logout-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login')), findsOneWidget);
    expect(store.stored, isNull);
  });

  testWidgets('demo mode opens home without storing anything', (tester) async {
    final store = FakeCredentialStore();
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(store: store, checker: (_) async {}),
    );

    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('logout')), findsOneWidget);
    expect(store.stored, isNull);
  });

  testWidgets('stored credentials auto-login on start', (tester) async {
    final store = FakeCredentialStore()
      ..stored = const Credentials(
        server: 'http://fake.test',
        username: 'user',
        password: 'pass',
      );
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(store: store, checker: (_) async {}),
    );

    expect(find.byKey(const Key('logout')), findsOneWidget);
  });

  testWidgets('M3U selector shows playlist fields and validates', (
    tester,
  ) async {
    final store = FakeCredentialStore();
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(
        store: store,
        checker: (_) async {},
        validateM3u: (_) async =>
            throw const AuthFailure(AuthFailureType.invalidPlaylist),
      ),
    );

    await tester.tap(find.byKey(const Key('source-m3u')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('playlist-url')), findsOneWidget);
    expect(find.byKey(const Key('epg-url')), findsOneWidget);
    expect(find.byKey(const Key('server')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('playlist-url')),
      'https://example.com/list.m3u',
    );
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();

    expect(
      find.text('Esa dirección no devuelve una lista M3U válida.'),
      findsOneWidget,
    );
    expect(store.storedM3u, isNull);
  });

  testWidgets('a valid M3U playlist opens home and stores the source', (
    tester,
  ) async {
    final store = FakeCredentialStore();
    await pumpApp(
      tester,
      repo: XtreamAuthRepository(
        store: store,
        checker: (_) async {},
        validateM3u: (_) async {},
      ),
    );

    await tester.tap(find.byKey(const Key('source-m3u')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('playlist-url')),
      'http://example.com/list.m3u',
    );
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('logout')), findsOneWidget);
    expect(store.storedM3u?.playlistUrl, 'http://example.com/list.m3u');
  });
}
