import 'package:streamora/features/updates/domain/update_release.dart';

/// Reads the latest stable release from where updates are
/// published. Implementations throw on network or server errors;
/// callers turn that into silence, never into a startup error.
abstract interface class LatestReleaseRepository {
  /// The latest stable release, or null when there is none that
  /// parses as a stable version.
  Future<UpdateRelease?> fetchLatest();
}
