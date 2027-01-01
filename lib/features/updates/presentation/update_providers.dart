import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/updates/data/device_update_installer.dart';
import 'package:streamora/features/updates/data/github_release_repository.dart';
import 'package:streamora/features/updates/data/prefs_update_store.dart';
import 'package:streamora/features/updates/data/store_page.dart';
import 'package:streamora/features/updates/domain/app_version.dart';
import 'package:streamora/features/updates/domain/update_installer.dart';
import 'package:streamora/features/updates/domain/update_release.dart';
import 'package:streamora/features/updates/domain/update_repository.dart';
import 'package:streamora/features/updates/domain/update_store.dart';

/// Version and channel baked into this build. Override in tests.
final buildInfoProvider = Provider<BuildInfo>(
  (ref) => BuildInfo.fromEnvironment(),
);

/// Latest-release source. Override in tests.
final latestReleaseRepositoryProvider = Provider<LatestReleaseRepository>(
  (ref) => GitHubReleaseRepository(),
);

/// Local update state storage. Override in tests.
final updateStoreProvider = Provider<UpdateStore>((ref) => PrefsUpdateStore());

/// Device installer. Override in tests.
final updateInstallerProvider = Provider<UpdateInstaller>(
  (ref) => DeviceUpdateInstaller(),
);

/// Opens Streamore in Microsoft Store. Override in tests.
final openStorePageProvider = Provider<Future<void> Function()>(
  (ref) => openStorePage,
);

/// Clock for the daily cache. Override in tests.
final updateNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Everything the notice dialog and the updates screen show.
class UpdateState {
  /// Creates state.
  const new({
    required this.buildInfo,
    this.latest,
    this.dismissedVersion,
    this.target = UpdateTarget.unsupported,
    this.checking = false,
    this.downloading = false,
    this.progress,
    this.message,
  });

  /// Version and channel of this build.
  final BuildInfo buildInfo;

  /// Latest stable release known, from GitHub or cache.
  final UpdateRelease? latest;

  /// Version silenced with No, if any.
  final AppVersion? dismissedVersion;

  /// What kind of device this is.
  final UpdateTarget target;

  /// Whether a check is running.
  final bool checking;

  /// Whether an update download is running.
  final bool downloading;

  /// Download progress as a fraction, null while unknown.
  final double? progress;

  /// Plain-language result of the last action, for the user.
  final String? message;

  /// Whether a newer version is waiting; drives the pending dot,
  /// even after saying No.
  bool get pending =>
      buildInfo.channel == UpdateChannel.github &&
      hasPendingUpdate(installed: buildInfo.version, latest: latest);

  /// Whether the notice dialog should show on this opening.
  bool get shouldPrompt => shouldShowUpdateNotice(
    channel: buildInfo.channel,
    installed: buildInfo.version,
    latest: latest,
    dismissedVersion: dismissedVersion,
  );

  /// Whether this device is used with a remote.
  bool get isTelevision => target == UpdateTarget.television;

  /// A copy with the given fields replaced. [message] and
  /// [progress] clear when not passed, as they describe the last
  /// action only.
  UpdateState copyWith({
    UpdateRelease? latest,
    AppVersion? dismissedVersion,
    UpdateTarget? target,
    bool? checking,
    bool? downloading,
    double? progress,
    String? message,
  }) => UpdateState(
    buildInfo: buildInfo,
    latest: latest ?? this.latest,
    dismissedVersion: dismissedVersion ?? this.dismissedVersion,
    target: target ?? this.target,
    checking: checking ?? this.checking,
    downloading: downloading ?? this.downloading,
    progress: progress,
    message: message,
  );
}

/// Drives the update check, the notice rules and installing.
class UpdateController extends Notifier<UpdateState> {
  @override
  UpdateState build() => UpdateState(buildInfo: ref.watch(buildInfoProvider));

  LatestReleaseRepository get _repository =>
      ref.read(latestReleaseRepositoryProvider);

  UpdateStore get _store => ref.read(updateStoreProvider);

  UpdateInstaller get _installer => ref.read(updateInstallerProvider);

  DateTime _now() => ref.read(updateNowProvider)();

  /// Checks on app entry, at most once a day, and reports whether
  /// the notice dialog should show. Store and test builds, and
  /// any failure, stay silent.
  Future<bool> checkOnLaunch() async {
    if (!state.buildInfo.canCheck || state.checking) return false;
    state = state.copyWith(checking: true);
    try {
      final stored = await _store.load();
      var latest = stored.cachedRelease;
      if (!stored.isFreshAt(_now())) {
        try {
          latest = await _repository.fetchLatest() ?? latest;
          await _store.save(
            stored.copyWith(lastCheckAt: _now(), cachedRelease: latest),
          );
        } on Object {
          // Offline or GitHub down: keep the cached answer, if
          // any, and never surface an error at startup.
        }
      }
      state = state.copyWith(
        latest: latest,
        dismissedVersion: stored.dismissedVersion,
        target: await _installer.target(),
        checking: false,
      );
      return state.shouldPrompt;
    } on Object {
      state = state.copyWith(checking: false);
      return false;
    }
  }

  /// Forces a check from the updates screen, ignoring the daily
  /// cache, and explains the result in plain language.
  Future<void> checkNow() async {
    if (!state.buildInfo.canCheck || state.checking) return;
    state = state.copyWith(checking: true);
    try {
      final stored = await _store.load();
      final latest = await _repository.fetchLatest();
      await _store.save(
        stored.copyWith(lastCheckAt: _now(), cachedRelease: latest),
      );
      state = state.copyWith(
        latest: latest,
        dismissedVersion: stored.dismissedVersion,
        target: await _installer.target(),
        checking: false,
        message:
            hasPendingUpdate(installed: state.buildInfo.version, latest: latest)
            ? null
            : 'Ya tienes la última versión.',
      );
    } on Object {
      state = state.copyWith(
        checking: false,
        message:
            'No se ha podido comprobar. Revisa tu conexión e '
            'inténtalo de nuevo.',
      );
    }
  }

  /// No: silences the pending version. Only a still newer
  /// release prompts after this; the pending dot stays.
  Future<void> dismiss() async {
    final latest = state.latest;
    if (latest == null) return;
    final stored = await _store.load();
    await _store.save(stored.copyWith(dismissedVersion: latest.version));
    state = state.copyWith(dismissedVersion: latest.version);
  }

  /// Downloads the matching asset and opens the system installer.
  Future<void> update() async {
    final latest = state.latest;
    if (latest == null || state.downloading) return;
    final asset = latest.assetFor(state.target);
    if (asset == null) {
      state = state.copyWith(
        message: 'Este aparato no tiene una descarga compatible.',
      );
      return;
    }
    state = state.copyWith(downloading: true);
    try {
      final outcome = await _installer.downloadAndOpen(
        asset,
        onProgress: (progress) {
          if (state.downloading) {
            state = state.copyWith(downloading: true, progress: progress);
          }
        },
      );
      state = state.copyWith(
        downloading: false,
        message: switch (outcome) {
          InstallOutcome.opened =>
            'Instalador abierto. Confirma ahí para terminar de '
                'actualizar.',
          InstallOutcome.needsInstallPermission when state.isTelevision =>
            'En los ajustes de la tele, permite que Streamore instale '
                'aplicaciones. Después vuelve aquí y pulsa Actualizar '
                'otra vez.',
          InstallOutcome.needsInstallPermission =>
            'Android necesita tu permiso para instalar desde '
                'Streamore. Actívalo y toca Actualizar otra vez.',
          InstallOutcome.unsupported =>
            'Este aparato no tiene una descarga compatible.',
        },
      );
    } on Object {
      state = state.copyWith(
        downloading: false,
        message:
            'No se ha podido descargar la actualización. Revisa '
            'tu conexión e inténtalo de nuevo.',
      );
    }
  }
}

/// The update controller.
final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);
