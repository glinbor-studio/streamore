// Renders the sync between the phone and a television or a computer: the code
// on one side and the choice on the other, over the real app.
//
// Separate file on purpose: the screens do not exist on the base, so they
// publish as new while the rest still render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_providers.dart';
import 'package:streamora/app/backup_store.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/app/sync_host_screen.dart';
import 'package:streamora/app/sync_screen.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/player/domain/playback.dart';

import '../app/sync_fakes.dart';
import '../features/auth/fakes.dart';
import 'screenshot_harness.dart';
import 'screenshots_test.dart';

BackupData _data({
  required int progress,
  required int watched,
  required int items,
  required int favorites,
}) => BackupData(
  progress: [
    for (var id = 1; id <= progress; id++)
      WatchProgress(
        key: 'movie:$id',
        kind: PlaybackKind.movie,
        id: id,
        title: 'Movie $id',
        positionMs: 1,
        durationMs: 2,
        updatedAtMs: id,
      ),
  ],
  watched: {for (var id = 1; id <= watched; id++) 'episode:$id'},
  items: [
    for (var id = 1; id <= items; id++)
      LibraryItem(
        key: 'movie:$id',
        kind: LibraryKind.movie,
        id: id,
        folderId: LibraryFolder.movies,
        addedAtMs: id,
      ),
  ],
  channels: ChannelPrefs(favorites: [for (var i = 1; i <= favorites; i++) i]),
);

Future<void> _pump(
  WidgetTester tester,
  Size size,
  double dpr, {
  required bool television,
  required FakeSyncLinks links,
  required FakeSyncHost host,
}) async {
  final blobs = <String, String?>{};
  final store = BackupStore(
    reader: (key) async => blobs[key],
    writer: (key, value) async => blobs[key] = value,
  );
  await store.restore(
    _data(progress: 12, watched: 148, items: 36, favorites: 9),
    'account',
  );
  await loadScreenshotFonts(tester);
  await pumpScreenshotApp(
    tester,
    size,
    dpr,
    authRepository: XtreamAuthRepository(
      store: FakeCredentialStore()
        ..stored = const Credentials(
          server: 'http://example.com:8080',
          username: 'usuario',
          password: 'password',
        ),
      checker: (_) async {},
    ),
    extraOverrides: [
      televisionProvider.overrideWith((ref) => television),
      hiddenLiveCategoriesAccountKeyProvider.overrideWith(
        buildHiddenLiveCategoriesAccountKey,
      ),
      backupStoreProvider.overrideWithValue(store),
      syncLinksProvider.overrideWithValue(links),
      syncClientProvider.overrideWithValue(
        (_) => FakeSyncClient(
          _data(progress: 5, watched: 31, items: 20, favorites: 4),
        ),
      ),
      syncHostStarterProvider.overrideWithValue(host.start),
    ],
  );
  await tester.pumpAndSettle();
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  for (final (platform, size, dpr) in [
    // The size a 1080p television reports.
    ('tv', const Size(960, 540), 2.0),
    ('windows', const Size(1280, 800), 1.0),
  ]) {
    testScreenshots('$platform sync code screenshots', (tester) async {
      if (platform == 'windows') {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      }
      final host = FakeSyncHost();
      await _pump(
        tester,
        size,
        dpr,
        television: platform == 'tv',
        links: FakeSyncLinks(),
        host: host,
      );
      await tap(tester, 'backup');
      await shotScreenshot(tester, '$platform-48-sync', dpr);
      await tap(tester, 'sync-show-code');
      await shotScreenshot(tester, '$platform-48-sync-code', dpr);
      host.events.onConnected();
      await tester.pumpAndSettle();
      await shotScreenshot(tester, '$platform-48-sync-connected', dpr);
      host.events.onDone();
      await tester.pumpAndSettle();
      await shotScreenshot(tester, '$platform-48-sync-done', dpr);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testScreenshots('android sync screenshots', (tester) async {
    const dpr = 2.625;
    final links = FakeSyncLinks();
    await _pump(
      tester,
      const Size(412, 892),
      dpr,
      television: false,
      links: links,
      host: FakeSyncHost(),
    );
    await tap(tester, 'profile-menu');
    await tap(tester, 'backup');
    await shotScreenshot(tester, 'android-48-sync', dpr);
    links.open(syncTestLink);
    await tester.pumpAndSettle();
    await shotScreenshot(tester, 'android-48-sync-choice', dpr);
    await tap(tester, 'sync-toDevice');
    await shotScreenshot(tester, 'android-48-sync-one-way', dpr);
    await tap(tester, 'sync-start');
    await shotScreenshot(tester, 'android-48-sync-done', dpr);
  });
}
