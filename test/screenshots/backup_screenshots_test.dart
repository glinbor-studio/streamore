// Renders the question asked before restoring a backup, over the real app
// with a fictional account. The screen behind it is in the sync screenshots.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/backup.dart';
import 'package:streamora/app/backup_files.dart';
import 'package:streamora/app/backup_screen.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/domain/channel_prefs.dart';
import 'package:streamora/features/catalog/domain/hidden_live_categories.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/player/domain/playback.dart';

import '../features/auth/fakes.dart';

import 'screenshot_harness.dart';
import 'screenshots_test.dart';

const _credentials = Credentials(
  server: 'http://example.com:8080',
  username: 'usuario',
  password: 'password',
);

class _Files implements BackupFiles {
  const new();

  @override
  Future<bool> save(String name, Uint8List bytes) async => true;

  @override
  Future<Uint8List?> open() async => Backup(
    accountKey: hiddenLiveCategoriesAccountKey(
      server: _credentials.server,
      username: _credentials.username,
    ),
    createdAt: DateTime(2026, 12, 29, 11, 18),
    data: BackupData(
      progress: [
        for (var id = 1; id <= 12; id++)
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
      watched: {for (var id = 1; id <= 148; id++) 'episode:$id'},
      folders: const [
        LibraryFolder(id: 'a', name: 'Verano'),
        LibraryFolder(id: 'b', name: 'En familia'),
      ],
      items: [
        for (var id = 1; id <= 36; id++)
          LibraryItem(
            key: 'movie:$id',
            kind: LibraryKind.movie,
            id: id,
            folderId: LibraryFolder.movies,
            addedAtMs: id,
          ),
      ],
      channels: const ChannelPrefs(favorites: [1, 2, 3, 4, 5, 6, 7, 8, 9]),
      hidden: const HiddenLiveCategories(ids: {1, 2, 3, 4}),
    ),
  ).encode();
}

void _suite(String platform, Size size, double dpr) {
  testScreenshots('$platform backup screenshots', (tester) async {
    if (platform == 'windows') {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    }
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      authRepository: XtreamAuthRepository(
        store: FakeCredentialStore()..stored = _credentials,
        checker: (_) async {},
      ),
      extraOverrides: [
        televisionProvider.overrideWith((ref) => platform == 'tv'),
        backupFilesProvider.overrideWithValue(const _Files()),
        hiddenLiveCategoriesAccountKeyProvider.overrideWith(
          buildHiddenLiveCategoriesAccountKey,
        ),
      ],
    );
    await tester.pumpAndSettle();

    final menu = find.byKey(const Key('profile-menu'));
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
    }
    // A television scrolls the rail.
    await tester.ensureVisible(find.byKey(const Key('backup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup')));
    await tester.pumpAndSettle();
    if (platform == 'tv') {
      // With the remote, so the selected button shows its ring.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    } else {
      await tester.tap(find.byKey(const Key('backup-restore')));
    }
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-46-backup-restore', dpr);
    debugDefaultTargetPlatformOverride = null;
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _suite('android', const Size(412, 892), 2.625);
  _suite('windows', const Size(1280, 800), 1);
  _suite('tv', const Size(960, 540), 2);
}
