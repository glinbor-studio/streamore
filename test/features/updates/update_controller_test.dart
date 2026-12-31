import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_installer.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/domain/update_repository.dart';
import 'package:streamora/features/updates/domain/update_store.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';

class _FakeRepository implements LatestReleaseRepository {
  new(this.release);

  UpdateRelease? release;
  int calls = 0;
  bool fails = false;

  @override
  Future<UpdateRelease?> fetchLatest() async {
    calls++;
    if (fails) throw Exception('offline');
    return release;
  }
}

class _FakeStore implements UpdateStore {
  StoredUpdateState state = const StoredUpdateState();

  @override
  Future<StoredUpdateState> load() async => state;

  @override
  Future<void> save(StoredUpdateState state) async => this.state = state;
}

class _FakeInstaller implements UpdateInstaller {
  UpdateTarget deviceTarget = UpdateTarget.android;
  InstallOutcome outcome = InstallOutcome.opened;
  ReleaseAsset? downloaded;

  @override
  Future<UpdateTarget> target() async => deviceTarget;

  @override
  Future<InstallOutcome> downloadAndOpen(
    ReleaseAsset asset, {
    required void Function(double? progress) onProgress,
  }) async {
    downloaded = asset;
    onProgress(0.5);
    onProgress(1);
    return outcome;
  }
}

UpdateRelease _release(String version) => UpdateRelease(
  version: AppVersion.tryParse(version)!,
  notes: 'Novedades',
  assets: [
    const ReleaseAsset(
      name: 'streamore-android.apk',
      downloadUrl: 'https://example.invalid/a.apk',
    ),
  ],
);

void main() {
  late _FakeRepository repository;
  late _FakeStore store;
  late _FakeInstaller installer;
  var now = DateTime.utc(2026, 12, 28, 9);

  ProviderContainer container({
    String version = '0.10.0',
    UpdateChannel channel = UpdateChannel.github,
  }) {
    final container = ProviderContainer(
      overrides: [
        buildInfoProvider.overrideWithValue(
          BuildInfo(version: AppVersion.tryParse(version), channel: channel),
        ),
        latestReleaseRepositoryProvider.overrideWithValue(repository),
        updateStoreProvider.overrideWithValue(store),
        updateInstallerProvider.overrideWithValue(installer),
        updateNowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    repository = _FakeRepository(_release('0.11.0'));
    store = _FakeStore();
    installer = _FakeInstaller();
    now = DateTime.utc(2026, 12, 28, 9);
  });

  test('prompts on launch and caches for a day', () async {
    final first = container();
    final controller = first.read(updateControllerProvider.notifier);

    expect(await controller.checkOnLaunch(), isTrue);
    expect(repository.calls, 1);
    expect(first.read(updateControllerProvider).pending, isTrue);

    // Same day, new opening: served from cache, prompts again
    // because Later stored nothing.
    final second = container();
    expect(
      await second.read(updateControllerProvider.notifier).checkOnLaunch(),
      isTrue,
    );
    expect(repository.calls, 1);

    // Next day it asks again.
    now = now.add(const Duration(days: 1, hours: 1));
    final third = container();
    expect(
      await third.read(updateControllerProvider.notifier).checkOnLaunch(),
      isTrue,
    );
    expect(repository.calls, 2);
  });

  test('no silences the version but keeps the pending dot', () async {
    final first = container();
    final controller = first.read(updateControllerProvider.notifier);
    await controller.checkOnLaunch();
    await controller.dismiss();

    final second = container();
    expect(
      await second.read(updateControllerProvider.notifier).checkOnLaunch(),
      isFalse,
    );
    expect(second.read(updateControllerProvider).pending, isTrue);

    repository.release = _release('0.12.0');
    now = now.add(const Duration(days: 2));
    final third = container();
    expect(
      await third.read(updateControllerProvider.notifier).checkOnLaunch(),
      isTrue,
    );
  });

  test('store and test builds never check', () async {
    for (final channel in UpdateChannel.values) {
      if (channel == UpdateChannel.github) continue;
      final c = container(channel: channel);
      expect(
        await c.read(updateControllerProvider.notifier).checkOnLaunch(),
        isFalse,
      );
      expect(c.read(updateControllerProvider).pending, isFalse);
    }
    expect(repository.calls, 0);
  });

  test('offline stays silent and keeps any cached answer', () async {
    repository.fails = true;
    final c = container();
    expect(
      await c.read(updateControllerProvider.notifier).checkOnLaunch(),
      isFalse,
    );
    expect(c.read(updateControllerProvider).message, isNull);
  });

  test('check now forces a fetch and explains the result', () async {
    store.state = StoredUpdateState(lastCheckAt: now);
    repository.release = _release('0.10.0');
    final c = container();
    final controller = c.read(updateControllerProvider.notifier);

    await controller.checkNow();

    expect(repository.calls, 1);
    expect(
      c.read(updateControllerProvider).message,
      'Ya tienes la última versión.',
    );
  });

  test('update downloads the matching asset and opens it', () async {
    final c = container();
    final controller = c.read(updateControllerProvider.notifier);
    await controller.checkOnLaunch();

    await controller.update();

    expect(installer.downloaded?.name, 'streamore-android.apk');
    final state = c.read(updateControllerProvider);
    expect(state.downloading, isFalse);
    expect(state.message, contains('Instalador abierto'));
  });

  test('television downloads the same file as a phone', () async {
    installer.deviceTarget = UpdateTarget.television;
    final c = container();
    final controller = c.read(updateControllerProvider.notifier);
    await controller.checkOnLaunch();

    await controller.update();

    expect(installer.downloaded?.name, 'streamore-android.apk');
    expect(
      c.read(updateControllerProvider).message,
      contains('Instalador abierto'),
    );
  });

  test('television explains the permission without saying tap', () async {
    installer
      ..deviceTarget = UpdateTarget.television
      ..outcome = InstallOutcome.needsInstallPermission;
    final c = container();
    final controller = c.read(updateControllerProvider.notifier);
    await controller.checkOnLaunch();

    await controller.update();

    final message = c.read(updateControllerProvider).message;
    expect(message, contains('permite que Streamore instale aplicaciones'));
    expect(message, isNot(contains('toca')));
  });
}
