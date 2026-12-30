// Renders the update notice over the real app and demo data: the
// dialog on entry, the updates screen behind the account menu and
// the rail entry with its pending dot, plus the television dialog
// with the Downloader code. A fake latest release stands in for
// GitHub, so no network is touched.
//
// Separate file on purpose: the screenshots action copies the PR
// tests onto the base to render the "before" side, and the updates
// feature does not exist there yet, so this file fails to load on
// the base and its screens publish as new while the rest still
// render their before.
//
// Skipped unless SCREENSHOTS_DIR is set.
// See .github/workflows/screenshots.yml.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_installer.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/domain/update_repository.dart';
import 'package:streamora/features/updates/domain/update_store.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';

import '../features/auth/fakes.dart';
import 'screenshot_harness.dart';
import 'screenshots_test.dart';

class _FakeRepository implements LatestReleaseRepository {
  @override
  Future<UpdateRelease?> fetchLatest() async => UpdateRelease(
    version: AppVersion.tryParse('v0.12.0')!,
    notes:
        '## Novedades\n\n'
        '- **Aviso de actualización**: la app avisa cuando hay una '
        'versión nueva y deja actualizar desde dentro.\n'
        '- **Guía completa**: la parrilla de todos los canales por '
        'horas en Directo.\n'
        '- **Arranque más rápido**: el catálogo carga antes.',
    assets: const [
      ReleaseAsset(
        name: 'streamore-android.apk',
        downloadUrl: 'https://example.invalid/a.apk',
      ),
      ReleaseAsset(
        name: 'streamore-windows-setup.exe',
        downloadUrl: 'https://example.invalid/setup.exe',
      ),
    ],
  );
}

class _FakeStore implements UpdateStore {
  StoredUpdateState state = const StoredUpdateState();

  @override
  Future<StoredUpdateState> load() async => state;

  @override
  Future<void> save(StoredUpdateState state) async => this.state = state;
}

class _FakeInstaller implements UpdateInstaller {
  new(this.deviceTarget);

  final UpdateTarget deviceTarget;

  @override
  Future<UpdateTarget> target() async => deviceTarget;

  @override
  Future<InstallOutcome> downloadAndOpen(
    ReleaseAsset asset, {
    required void Function(double? progress) onProgress,
  }) async => InstallOutcome.opened;
}

void _suite(
  String platform,
  Size size,
  double dpr,
  UpdateTarget target, {
  required bool wide,
}) {
  testScreenshots('$platform update screenshots', (tester) async {
    await loadScreenshotFonts(tester);
    await pumpScreenshotApp(
      tester,
      size,
      dpr,
      // With an account, the menu of the phone shows every entry.
      authRepository: wide
          ? null
          : XtreamAuthRepository(
              store: FakeCredentialStore()
                ..stored = const Credentials(
                  server: 'http://example.com:8080',
                  username: 'usuario',
                  password: 'password',
                ),
              checker: (_) async {},
            ),
      extraOverrides: [
        buildInfoProvider.overrideWithValue(
          BuildInfo(
            version: AppVersion.tryParse('0.11.0'),
            channel: UpdateChannel.github,
          ),
        ),
        latestReleaseRepositoryProvider.overrideWithValue(_FakeRepository()),
        updateStoreProvider.overrideWithValue(_FakeStore()),
        updateInstallerProvider.overrideWithValue(_FakeInstaller(target)),
      ],
    );
    if (wide) await enterDemoScreenshot(tester);
    await tester.pumpAndSettle();

    // The notice shows on entry, over the home sections.
    expect(find.byKey(const Key('update-notice-dialog')), findsOneWidget);
    await shotScreenshot(tester, '$platform-42-update-dialog', dpr);

    await tester.tap(find.byKey(const Key('update-later')));
    await tester.pumpAndSettle();

    if (!wide) {
      await tester.tap(find.byKey(const Key('profile-menu')));
      await tester.pumpAndSettle();
      await shotScreenshot(tester, '$platform-42-account-menu', dpr);
    }
    await tester.tap(find.byKey(const Key('updates')).hitTestable());
    await tester.pumpAndSettle();
    await shotScreenshot(tester, '$platform-42-updates-screen', dpr);
  });
}

void main() {
  if (screenshotsDir == null) {
    test('screenshots skipped (SCREENSHOTS_DIR not set)', () {}, skip: true);
    return;
  }
  _suite(
    'android',
    const Size(412, 892),
    2.625,
    UpdateTarget.android,
    wide: false,
  );
  _suite('windows', const Size(1280, 800), 1, UpdateTarget.windows, wide: true);
  _suite('tv', const Size(1920, 1080), 1, UpdateTarget.television, wide: true);
}
