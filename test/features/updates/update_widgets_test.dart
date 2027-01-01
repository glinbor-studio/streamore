import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_installer.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/domain/update_repository.dart';
import 'package:streamora/features/updates/domain/update_store.dart';
import 'package:streamora/features/updates/presentation/update_dialog.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/features/updates/presentation/updates_screen.dart';
import 'package:streamora/shared/theme/app_theme.dart';

class _Repository implements LatestReleaseRepository {
  @override
  Future<UpdateRelease?> fetchLatest() async => UpdateRelease(
    version: AppVersion.tryParse('v0.11.0')!,
    notes: '## Novedades\n\n- **Guía completa** de canales.',
    assets: const [
      ReleaseAsset(
        name: 'streamore-android.apk',
        downloadUrl: 'https://example.invalid/a.apk',
      ),
    ],
  );
}

class _Store implements UpdateStore {
  StoredUpdateState state = const StoredUpdateState();

  @override
  Future<StoredUpdateState> load() async => state;

  @override
  Future<void> save(StoredUpdateState state) async => this.state = state;
}

class _Installer implements UpdateInstaller {
  new(this.deviceTarget);

  final UpdateTarget deviceTarget;
  int downloads = 0;

  @override
  Future<UpdateTarget> target() async => deviceTarget;

  @override
  Future<InstallOutcome> downloadAndOpen(
    ReleaseAsset asset, {
    required void Function(double? progress) onProgress,
  }) async {
    downloads++;
    onProgress(1);
    return InstallOutcome.opened;
  }
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required Widget home,
  UpdateTarget target = UpdateTarget.android,
  UpdateChannel channel = UpdateChannel.github,
  _Store? store,
  Future<void> Function()? openStore,
}) async {
  final container = ProviderContainer(
    overrides: [
      buildInfoProvider.overrideWithValue(
        BuildInfo(version: AppVersion.tryParse('0.10.0'), channel: channel),
      ),
      if (openStore != null) openStorePageProvider.overrideWithValue(openStore),
      latestReleaseRepositoryProvider.overrideWithValue(_Repository()),
      updateStoreProvider.overrideWithValue(store ?? _Store()),
      updateInstallerProvider.overrideWithValue(_Installer(target)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(updateControllerProvider.notifier).checkOnLaunch();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.dark(), home: home),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('dialog shows version, notes and the three actions', (
    tester,
  ) async {
    var updated = false;
    var later = false;
    var dismissed = false;
    late UpdateState state;
    final container = await _pump(
      tester,
      home: Builder(
        builder: (context) => const Scaffold(body: SizedBox.shrink()),
      ),
    );
    state = container.read(updateControllerProvider);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: UpdateNoticeDialog(
            state: state,
            onUpdate: () => updated = true,
            onLater: () => later = true,
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );

    expect(find.text('Actualización disponible: v0.11.0'), findsOneWidget);
    expect(find.textContaining('Guía completa'), findsOneWidget);
    expect(find.text('Actualizar'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);

    await tester.tap(find.byKey(const Key('update-now')));
    await tester.tap(find.byKey(const Key('update-later')));
    await tester.tap(find.byKey(const Key('update-dismiss')));
    expect(updated, isTrue);
    expect(later, isTrue);
    expect(dismissed, isTrue);
  });

  testWidgets('television dialog updates and keeps the code as plan B', (
    tester,
  ) async {
    final container = await _pump(
      tester,
      target: UpdateTarget.television,
      home: const Scaffold(body: SizedBox.shrink()),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: UpdateNoticeDialog(
            state: container.read(updateControllerProvider),
            onUpdate: () {},
            onLater: () {},
            onDismiss: () {},
          ),
        ),
      ),
    );

    expect(find.textContaining('4392890'), findsOneWidget);
    expect(find.text('Actualizar'), findsOneWidget);
    expect(find.text('Más tarde'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
  });

  testWidgets('television keeps the focus on Update while downloading', (
    tester,
  ) async {
    final container = await _pump(
      tester,
      target: UpdateTarget.television,
      home: const Scaffold(body: SizedBox.shrink()),
    );
    final state = container.read(updateControllerProvider);
    Future<void> show(UpdateState state) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: UpdateNoticeDialog(
            state: state,
            onUpdate: () {},
            onLater: () {},
            onDismiss: () {},
          ),
        ),
      ),
    );
    bool focused() =>
        Focus.of(tester.element(find.text('Actualizar'))).hasPrimaryFocus;

    await show(state);
    await tester.pumpAndSettle();
    expect(focused(), isTrue);

    await show(state.copyWith(downloading: true, progress: 0.5));
    await tester.pump();
    expect(focused(), isTrue);
  });

  testWidgets('updates screen updates a television with the remote', (
    tester,
  ) async {
    await _pump(
      tester,
      target: UpdateTarget.television,
      home: const UpdatesScreen(),
    );

    expect(find.textContaining('4392890'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.textContaining('Instalador abierto'), findsOneWidget);
  });

  testWidgets('updates screen shows versions, notes and actions', (
    tester,
  ) async {
    await _pump(tester, home: const UpdatesScreen());

    expect(find.text('Actualizaciones'), findsOneWidget);
    expect(find.text('Versión instalada: v0.10.0'), findsOneWidget);
    expect(find.text('Actualización disponible: v0.11.0'), findsOneWidget);
    expect(find.textContaining('Guía completa'), findsOneWidget);
    expect(find.byKey(const Key('updates-update')), findsOneWidget);
    expect(find.byKey(const Key('updates-check')), findsOneWidget);
  });

  testWidgets('silenced update stays reachable on the screen', (tester) async {
    final store = _Store()
      ..state = StoredUpdateState(
        lastCheckAt: DateTime.now(),
        cachedRelease: UpdateRelease(
          version: AppVersion.tryParse('v0.11.0')!,
          notes: 'Novedades',
          assets: const [],
        ),
        dismissedVersion: AppVersion.tryParse('v0.11.0'),
      );
    final container = await _pump(
      tester,
      store: store,
      home: const UpdatesScreen(),
    );

    expect(container.read(updateControllerProvider).pending, isTrue);
    expect(find.text('Actualización disponible: v0.11.0'), findsOneWidget);
  });

  testWidgets('a Store install opens Microsoft Store from the screen', (
    tester,
  ) async {
    var opened = 0;
    await _pump(
      tester,
      channel: UpdateChannel.store,
      home: const UpdatesScreen(),
      openStore: () async => opened++,
    );

    expect(
      find.text('Las actualizaciones llegan desde Microsoft Store.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('updates-open-store')));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('says so when Microsoft Store does not open', (tester) async {
    await _pump(
      tester,
      channel: UpdateChannel.store,
      home: const UpdatesScreen(),
      openStore: () async => throw const OSError('no store'),
    );

    await tester.tap(find.byKey(const Key('updates-open-store')));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo abrir Microsoft Store.'), findsOneWidget);
  });

  testWidgets('other installs have no Store button', (tester) async {
    await _pump(tester, home: const UpdatesScreen(), openStore: () async {});

    expect(find.byKey(const Key('updates-open-store')), findsNothing);
  });
}
