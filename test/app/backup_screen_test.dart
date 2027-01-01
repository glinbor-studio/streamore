import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_files.dart';
import 'package:streamora/app/backup_providers.dart';
import 'package:streamora/app/backup_screen.dart';
import 'package:streamora/app/backup_store.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/app/watched.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/player/data/prefs_watched_repository.dart';
import 'package:streamora/main.dart';
import 'package:streamora/shared/widgets/nav.dart';

import '../features/auth/fakes.dart';

const _credentials = Credentials(
  server: 'http://provider.test:8080',
  username: 'secretuser',
  password: 'secretpass',
);

class _Files implements BackupFiles {
  Uint8List? toOpen;
  bool noPicker = false;
  final saved = <String, Uint8List>{};

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    if (noPicker) throw const NoFilePickerException();
    saved[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> open() async => toOpen;
}

void main() {
  late FakeCredentialStore credentials;
  late _Files files;
  final blobs = <String, String>{};
  final account = hiddenLiveCategoriesAccountKey(
    server: _credentials.server,
    username: _credentials.username,
  );

  setUp(() {
    credentials = FakeCredentialStore()..stored = _credentials;
    files = _Files();
    blobs
      ..clear()
      ..[watchedPrefsKey] = jsonEncode(['movie:1']);
  });

  Uint8List copyOf(Set<String> watched, {String? accountKey}) => Backup(
    accountKey: accountKey ?? account,
    createdAt: DateTime(2026, 12, 29, 9, 5),
    data: BackupData(watched: watched),
  ).encode();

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
              writer: (key, value) async =>
                  value == null ? blobs.remove(key) : blobs[key] = value,
            ),
          ),
          backupFilesProvider.overrideWithValue(files),
        ],
        child: const StreamoraApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openScreen(WidgetTester tester) async {
    final menu = find.byKey(const Key('profile-menu'));
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('backup')));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Object? watched() => jsonDecode(blobs[watchedPrefsKey]!);

  testWidgets('exports a file without the account details', (tester) async {
    await pumpApp(tester);
    await openScreen(tester);
    await tap(tester, 'backup-export');

    expect(find.text('Copia guardada.'), findsOneWidget);
    final MapEntry(:key, :value) = files.saved.entries.single;
    expect(key, matches(r'^streamore-copia-\d{4}-\d\d-\d\d\.json$'));
    expect(Backup.decode(value).data.watched, {'movie:1'});
    final text = utf8.decode(value);
    for (final secret in ['provider.test', 'secretuser', 'secretpass']) {
      expect(text, isNot(contains(secret)));
    }
  });

  testWidgets('the message appears below without moving the buttons', (
    tester,
  ) async {
    await pumpApp(tester);
    await openScreen(tester);
    final export = find.byKey(const Key('backup-export'));
    final before = tester.getTopLeft(export);

    await tap(tester, 'backup-export');
    expect(find.text('Copia guardada.'), findsOneWidget);
    expect(tester.getTopLeft(export), before);
  });

  testWidgets('combining adds the copy to what is here', (tester) async {
    files.toOpen = copyOf({'movie:2'});
    await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StreamoraApp)),
    );
    expect(await container.read(watchedKeysProvider.future), {'movie:1'});
    await openScreen(tester);
    await tap(tester, 'backup-restore');
    expect(find.textContaining('29/12/2026, 09:05'), findsOneWidget);
    expect(find.text('• 1 marca de visto'), findsOneWidget);
    expect(watched(), ['movie:1']);

    await tap(tester, 'restore-merge');
    expect(find.text('Copia restaurada.'), findsOneWidget);
    expect(watched(), ['movie:1', 'movie:2']);
    // What is on screen reloads without restarting the app.
    expect(await container.read(watchedKeysProvider.future), {
      'movie:1',
      'movie:2',
    });
  });

  testWidgets('replacing leaves only the copy', (tester) async {
    files.toOpen = copyOf({'movie:2'});
    await pumpApp(tester);
    await openScreen(tester);
    await tap(tester, 'backup-restore');
    await tap(tester, 'restore-replace');
    expect(watched(), ['movie:2']);
  });

  testWidgets('cancelling changes nothing', (tester) async {
    files.toOpen = copyOf({'movie:2'});
    await pumpApp(tester);
    await openScreen(tester);
    final before = {...blobs};
    await tap(tester, 'backup-restore');
    await tap(tester, 'restore-cancel');
    expect(blobs, before);
    expect(find.text('Copia restaurada.'), findsNothing);
  });

  testWidgets('a copy of another account or a damaged one is refused', (
    tester,
  ) async {
    await pumpApp(tester);
    await openScreen(tester);
    final before = {...blobs};

    files.toOpen = copyOf({'movie:2'}, accountKey: 'xtream-other');
    await tap(tester, 'backup-restore');
    expect(find.textContaining('es de otra cuenta'), findsOneWidget);

    files.toOpen = Uint8List.fromList([1, 2, 3]);
    await tap(tester, 'backup-restore');
    expect(find.textContaining('está dañado'), findsOneWidget);
    expect(find.byKey(const Key('restore-merge')), findsNothing);
    expect(blobs, before);
  });

  testWidgets('explains when there is no file picker', (tester) async {
    files.noPicker = true;
    await pumpApp(tester);
    await openScreen(tester);
    await tap(tester, 'backup-export');
    expect(find.textContaining('para elegir archivos'), findsOneWidget);
  });

  testWidgets('works with a remote from the rail', (tester) async {
    files.toOpen = copyOf({'movie:2'});
    await pumpApp(tester, size: const Size(1280, 800));
    await openScreen(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('¿Restaurar esta copia?'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(watched(), ['movie:1', 'movie:2']);
  });

  testWidgets('sign out is reached with a remote on a short TV screen', (
    tester,
  ) async {
    // Android TV at 1080p reports 960x540.
    await pumpApp(tester, size: const Size(960, 540));
    final logout = find.byKey(const Key('logout'));
    bool focused() =>
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<IconRail>() !=
        null;
    for (var i = 0; i < 6 && !focused(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
    }
    expect(focused(), isTrue);
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(logout.hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('¿Cerrar sesión?'), findsOneWidget);
  });

  testWidgets('Demo Mode has no copy to make', (tester) async {
    credentials.stored = null;
    await pumpApp(tester);
    await tester.ensureVisible(find.text('Modo demo'));
    await tester.tap(find.text('Modo demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('logout')), findsOneWidget);
    expect(find.byKey(const Key('backup')), findsNothing);
  });
}
