import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_providers.dart';
import 'package:streamora/app/backup_store.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/app/sync_client.dart';
import 'package:streamora/app/sync_host_screen.dart';
import 'package:streamora/app/sync_screen.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/player/data/prefs_watched_repository.dart';
import 'package:streamora/main.dart';

import '../features/auth/fakes.dart';
import 'sync_fakes.dart';

const _credentials = Credentials(
  server: 'http://provider.test:8080',
  username: 'secretuser',
  password: 'secretpass',
);

void main() {
  late FakeCredentialStore credentials;
  late FakeSyncLinks links;
  late FakeSyncClient client;
  late FakeSyncHost host;
  late bool television;
  late bool diskFull;
  final blobs = <String, String>{};
  final account = hiddenLiveCategoriesAccountKey(
    server: _credentials.server,
    username: _credentials.username,
  );

  setUp(() {
    credentials = FakeCredentialStore()..stored = _credentials;
    links = FakeSyncLinks();
    client = FakeSyncClient(const BackupData(watched: {'movie:2', 'movie:3'}));
    host = FakeSyncHost();
    television = false;
    diskFull = false;
    blobs
      ..clear()
      ..[watchedPrefsKey] = jsonEncode(['movie:1']);
  });

  Future<void> pumpApp(WidgetTester tester, {Size? size}) async {
    tester.view
      ..physicalSize = size ?? const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            XtreamAuthRepository(store: credentials, checker: (_) async {}),
          ),
          hiddenLiveCategoriesAccountKeyProvider.overrideWith(
            buildHiddenLiveCategoriesAccountKey,
          ),
          televisionProvider.overrideWith((ref) => television),
          catalogRepositoryProvider.overrideWithValue(
            DemoCatalogRepository(
              () => Future.syncValue(
                File('assets/demo/demo.json').readAsStringSync(),
              ),
            ),
          ),
          watchedRepositoryProvider.overrideWithValue(
            PrefsWatchedRepository(reader: () async => blobs[watchedPrefsKey]),
          ),
          backupStoreProvider.overrideWithValue(
            BackupStore(
              reader: (key) async => blobs[key],
              writer: (key, value) async {
                if (diskFull) throw StateError('disk full');
                value == null ? blobs.remove(key) : blobs[key] = value;
              },
            ),
          ),
          syncLinksProvider.overrideWithValue(links),
          syncClientProvider.overrideWithValue((_) => client),
          syncHostStarterProvider.overrideWithValue(host.start),
        ],
        child: const StreamoraApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Object? watched() => jsonDecode(blobs[watchedPrefsKey]!);

  group('in the phone', () {
    testWidgets('both devices end with the same', (tester) async {
      links.waiting = syncTestLink;
      await pumpApp(tester);
      expect(find.text('Sincronizar con la tele'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(watched(), ['movie:1']);
      expect(client.finished, isEmpty);

      await tap(tester, 'sync-start');
      expect(find.text('Sincronizado'), findsOneWidget);
      expect(watched(), ['movie:1', 'movie:2', 'movie:3']);
      final left = client.finished.single!;
      expect(left.accountKey, account);
      expect(left.data.watched, {'movie:1', 'movie:2', 'movie:3'});
      // What is on screen reloads without restarting the app.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StreamoraApp)),
      );
      expect(await container.read(watchedKeysProvider.future), hasLength(3));

      await tap(tester, 'sync-action');
      expect(find.byType(SyncScreen), findsNothing);
    });

    testWidgets('only the other device changes', (tester) async {
      links.waiting = syncTestLink;
      await pumpApp(tester);
      expect(find.byKey(const Key('sync-warning')), findsNothing);
      await tap(tester, 'sync-toDevice');
      expect(
        find.text('Se borrará lo que solo esté en la tele.'),
        findsOneWidget,
      );
      await tap(tester, 'sync-start');
      expect(watched(), ['movie:1']);
      expect(client.finished.single!.data.watched, {'movie:1'});
    });

    testWidgets('only the phone changes', (tester) async {
      links.waiting = syncTestLink;
      // The other device only has to know that it is over.
      client.finishProblem = SyncProblem.unknown;
      await pumpApp(tester);
      await tap(tester, 'sync-toPhone');
      expect(
        find.text('Se borrará lo que solo esté en este móvil.'),
        findsOneWidget,
      );
      await tap(tester, 'sync-start');
      expect(watched(), ['movie:2', 'movie:3']);
      expect(find.text('Sincronizado'), findsOneWidget);
    });

    testWidgets('cancelling changes nothing', (tester) async {
      links.waiting = syncTestLink;
      await pumpApp(tester);
      await tap(tester, 'sync-cancel');
      expect(find.byType(SyncScreen), findsNothing);
      expect(watched(), ['movie:1']);
      expect(client.finished, isEmpty);
    });

    testWidgets('changes nothing when the other device does not', (
      tester,
    ) async {
      links.waiting = syncTestLink;
      client.finishProblem = SyncProblem.failed;
      await pumpApp(tester);
      await tap(tester, 'sync-start');
      expect(find.textContaining('No se ha cambiado nada'), findsOneWidget);
      expect(watched(), ['movie:1']);

      client.finishProblem = null;
      await tap(tester, 'sync-action');
      await tap(tester, 'sync-start');
      expect(find.text('Sincronizado'), findsOneWidget);
    });

    testWidgets('says so when only the other device has finished', (
      tester,
    ) async {
      links.waiting = syncTestLink;
      await pumpApp(tester);
      diskFull = true;
      await tap(tester, 'sync-start');
      expect(client.finished, hasLength(1));
      expect(
        find.textContaining('no se han podido guardar en este móvil'),
        findsOneWidget,
      );
      expect(watched(), ['movie:1']);
      expect(find.byKey(const Key('sync-action')), findsNothing);
    });

    testWidgets('says so when the end is not known', (tester) async {
      links.waiting = syncTestLink;
      client.finishProblem = SyncProblem.unknown;
      await pumpApp(tester);
      await tap(tester, 'sync-start');
      expect(find.textContaining('no se sabe si la tele'), findsOneWidget);
      expect(watched(), ['movie:1']);
    });

    testWidgets('explains why it cannot start', (tester) async {
      await pumpApp(tester);
      for (final (problem, text) in [
        (SyncProblem.unreachable, 'No se puede conectar'),
        (SyncProblem.wrongCode, 'ya no vale'),
        (SyncProblem.otherAccount, 'cuentas distintas'),
        (SyncProblem.oldPhone, 'Actualiza la app en este móvil'),
      ]) {
        client.readProblem = problem;
        links.open(syncTestLink);
        await tester.pumpAndSettle();
        expect(find.textContaining(text), findsOneWidget, reason: problem.name);
      }
      expect(watched(), ['movie:1']);
    });

    testWidgets('a link that is not of a sync is ignored', (tester) async {
      links.waiting = 'streamore://sync/8.8.8.8:80/ABCDEFGHJKMN';
      await pumpApp(tester);
      expect(find.byType(SyncScreen), findsNothing);
    });

    testWidgets('Demo Mode asks for an account', (tester) async {
      credentials.stored = null;
      await pumpApp(tester);
      await tester.ensureVisible(find.text('Modo demo'));
      await tester.tap(find.text('Modo demo'));
      await tester.pumpAndSettle();
      links.open(syncTestLink);
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Entra con tu cuenta'), findsOneWidget);
      expect(find.byType(SyncScreen), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('its menu explains where the code is', (tester) async {
      await pumpApp(tester);
      await tap(tester, 'profile-menu');
      await tap(tester, 'backup');
      expect(find.text('Sincronizar con la tele o el PC'), findsOneWidget);
      expect(find.byKey(const Key('sync-show-code')), findsNothing);
    });
  });

  group('in the device with the code', () {
    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    Future<void> openCode(WidgetTester tester) async {
      television = true;
      await pumpApp(tester, size: const Size(960, 540));
      await tap(tester, 'backup');
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byKey(const Key('sync-qr')), findsOneWidget);
    }

    testWidgets('the television takes the data with only the remote', (
      tester,
    ) async {
      await openCode(tester);
      expect(host.events.accountKey, account);
      expect((await host.events.load()).data.watched, {'movie:1'});
      host.events.onConnected();
      await tester.pumpAndSettle();
      expect(find.textContaining('Móvil conectado'), findsOneWidget);

      await host.events.restore(const BackupData(watched: {'movie:7'}));
      host.events.onDone();
      await tester.pumpAndSettle();
      expect(watched(), ['movie:7']);
      expect(find.text('Sincronizado'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(SyncHostScreen), findsNothing);
    });

    testWidgets('leaving closes the code', (tester) async {
      await openCode(tester);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(SyncHostScreen), findsNothing);
      expect(host.closes, 1);
      await expectLater(
        host.events.restore(const BackupData(watched: {'movie:7'})),
        throwsStateError,
      );
      expect(watched(), ['movie:1']);
    });

    testWidgets('an expired code can be replaced', (tester) async {
      await openCode(tester);
      host.events.onExpired();
      await tester.pumpAndSettle();
      expect(find.textContaining('ha caducado'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter);
      expect(host.starts, 2);
      expect(find.byKey(const Key('sync-qr')), findsOneWidget);
    });

    testWidgets('explains that there is no network', (tester) async {
      television = true;
      host.network = false;
      await pumpApp(tester, size: const Size(960, 540));
      await tap(tester, 'backup');
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.textContaining('red de casa'), findsOneWidget);
      host.network = true;
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byKey(const Key('sync-qr')), findsOneWidget);
    });

    testWidgets('Windows warns about its firewall', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await pumpApp(tester, size: const Size(1280, 800));
      await tap(tester, 'backup');
      await tap(tester, 'sync-show-code');
      expect(find.textContaining('Si Windows pregunta'), findsOneWidget);
      expect(find.textContaining('la misma red que el PC'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
