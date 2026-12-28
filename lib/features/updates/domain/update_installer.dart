import 'package:streamora/features/updates/domain/update_release.dart';

/// How a download-and-install attempt ended.
enum InstallOutcome {
  /// The system installer was opened; the user confirms there.
  opened,

  /// Android does not allow installing from Streamore yet; the
  /// system setting for it was opened and the user taps Update
  /// again afterwards.
  needsInstallPermission,

  /// This device has no matching download.
  unsupported,
}

/// Downloads a release asset and opens its installer.
abstract interface class UpdateInstaller {
  /// What kind of device this is, which picks the asset.
  Future<UpdateTarget> target();

  /// Downloads [asset] reporting progress as a fraction (null
  /// while the size is unknown) and opens the installer.
  Future<InstallOutcome> downloadAndOpen(
    ReleaseAsset asset, {
    required void Function(double? progress) onProgress,
  });
}
