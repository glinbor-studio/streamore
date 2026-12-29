import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/data/file_catalog_snapshots.dart';
import 'package:streamora/features/catalog/data/prefs_hidden_live_categories_repository.dart';
import 'package:streamora/features/catalog/data/prefs_programme_reminder_repository.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/main.dart';

import '../features/auth/fakes.dart';
import '../features/catalog/reminder_fakes.dart';

const _old = Credentials(
  server: 'http://old.test',
  username: 'user',
  password: 'pass',
);

String _keyOf(String server) =>
    hiddenLiveCategoriesAccountKey(server: server, username: 'user');

void main() {
  late FakeCredentialStore store;
  late AuthFailure? failure;
  late Directory folder;
  late FakeAlarms alarms;
  final blobs = <String, String?>{};

  Future<String?> Function() reader(String name) =>
      () async => blobs[name];
  Future<void> Function(String) writer(String name) =>
      (value) async => blobs[name] = value;

  setUp(() {
    store = FakeCredentialStore()..stored = _old;
    failure = null;
    alarms = FakeAlarms();
    blobs.clear();
    folder = Directory.systemTemp.createTempSync('edit_account');
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          imageCacheClearerProvider.overrideWithValue(() async {}),
          authRepositoryProvider.overrideWithValue(
            XtreamAuthRepository(
              store: store,
              checker: (_) async {
                if (failure != null) throw failure!;
              },
              validateM3u: (_) async {},
            ),
          ),
          hiddenLiveCategoriesAccountKeyProvider.overrideWith(
            buildHiddenLiveCategoriesAccountKey,
          ),
          catalogSnapshotsProvider.overrideWithValue(
            FileCatalogSnapshots(folder: () async => folder),
          ),
          catalogRepositoryProvider.overrideWithValue(
            DemoCatalogRepository(
              () => Future.syncValue(
                File('assets/demo/demo.json').readAsStringSync(),
              ),
            ),
          ),
          progressRepositoryProvider.overrideWithValue(
            PrefsProgressRepository(
              reader: reader('progress'),
              writer: writer('progress'),
            ),
          ),
          hiddenLiveCategoriesRepositoryProvider.overrideWithValue(
            PrefsHiddenLiveCategoriesRepository(
              reader: reader('hidden'),
              writer: writer('hidden'),
            ),
          ),
          programmeReminderRepositoryProvider.overrideWithValue(
            PrefsProgrammeReminderRepository(
              reader: reader('reminders'),
              writer: writer('reminders'),
            ),
          ),
          programmeReminderAlarmsProvider.overrideWithValue(alarms),
        ],
        child: const StreamoraApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester) async {
    final menu = find.byKey(const Key('profile-menu'));
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('edit-account')));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('login')));
    await tester.tap(find.byKey(const Key('login')));
    await tester.pumpAndSettle();
  }

  String fieldText(WidgetTester tester, String key) => tester
      .widget<EditableText>(
        find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byType(EditableText),
        ),
      )
      .controller
      .text;

  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    testWidgets('a new server keeps the local data (${size.width.toInt()})', (
      tester,
    ) async {
      final start = DateTime.now().add(const Duration(hours: 3));
      blobs['progress'] = jsonEncode([
        const WatchProgress(
          key: 'movie:1',
          kind: PlaybackKind.movie,
          id: 1,
          title: 'Sintel',
          positionMs: 60000,
          durationMs: 600000,
          updatedAtMs: 1,
        ).toJson(),
      ]);
      blobs['hidden'] = jsonEncode({
        _keyOf(_old.server): const HiddenLiveCategories(ids: {2}).toJson(),
      });
      await PrefsProgrammeReminderRepository(
        reader: reader('reminders'),
        writer: writer('reminders'),
      ).save([
        ProgrammeReminder(
          accountKey: _keyOf(_old.server),
          channelId: 7,
          channelTitle: 'Canal',
          title: 'Programa',
          start: start,
          end: start.add(const Duration(hours: 1)),
          notifyAt: start,
        ),
      ]);
      final progress = blobs['progress'];
      final snapshots = Directory(
        '${folder.path}/catalog/${_keyOf(_old.server)}',
      )..createSync(recursive: true);

      await pumpApp(tester, size);
      await openEditor(tester);
      expect(fieldText(tester, 'server'), 'http://old.test');
      expect(fieldText(tester, 'username'), 'user');
      expect(find.byKey(const Key('source-m3u')), findsNothing);
      expect(find.byKey(const Key('demo')), findsNothing);

      await tester.enterText(find.byKey(const Key('server')), 'new.test');
      await save(tester);

      expect(find.byKey(const Key('login')), findsNothing);
      expect(find.text('Cuenta actualizada.'), findsOneWidget);
      expect(store.stored?.server, 'http://new.test');
      expect(store.stored?.password, 'pass');
      expect(blobs['progress'], progress);
      final hidden = PrefsHiddenLiveCategoriesRepository(
        reader: reader('hidden'),
        writer: writer('hidden'),
      );
      expect((await hidden.load(_keyOf('http://new.test'))).ids, {2});
      expect((await hidden.load(_keyOf(_old.server))).ids, isEmpty);
      expect(blobs['reminders'], contains(_keyOf('http://new.test')));
      expect(blobs['reminders'], isNot(contains(_keyOf(_old.server))));
      expect(
        alarms.scheduled.keys.single,
        startsWith(_keyOf('http://new.test')),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      expect(snapshots.existsSync(), isFalse);
    });
  }

  testWidgets('a remote starts on save and goes up to the fields', (
    tester,
  ) async {
    await pumpApp(tester, const Size(1280, 800));
    await openEditor(tester);
    expect(
      Focus.of(tester.element(find.text('Guardar'))).hasPrimaryFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    final password = find.descendant(
      of: find.byKey(const Key('password')),
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(password).focusNode.hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('a rejected change leaves the account as it was', (tester) async {
    await pumpApp(tester, const Size(400, 800));
    await openEditor(tester);
    failure = const AuthFailure(AuthFailureType.unauthorized);
    await tester.enterText(find.byKey(const Key('password')), 'wrong');
    await save(tester);

    expect(find.text('Usuario o contraseña incorrectos.'), findsOneWidget);
    expect(find.text('Editar cuenta'), findsOneWidget);
    expect(store.stored?.password, 'pass');
  });

  testWidgets('a playlist account edits its addresses', (tester) async {
    store
      ..stored = null
      ..storedM3u = const M3uSource(playlistUrl: 'https://old.test/a.m3u');
    await pumpApp(tester, const Size(400, 800));
    await openEditor(tester);
    expect(fieldText(tester, 'playlist-url'), 'https://old.test/a.m3u');
    expect(find.byKey(const Key('server')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('playlist-url')),
      'https://new.test/a.m3u',
    );
    await save(tester);

    expect(store.storedM3u?.playlistUrl, 'https://new.test/a.m3u');
  });

  testWidgets('the demo has no account to edit', (tester) async {
    store.stored = null;
    await pumpApp(tester, const Size(1280, 800));
    await tester.ensureVisible(find.byKey(const Key('demo')));
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('logout')), findsOneWidget);
    expect(find.byKey(const Key('edit-account')), findsNothing);
  });
}
