import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

/// Persists credentials between app launches.
abstract interface class CredentialStore {
  /// Returns the stored credentials, or null when there are none.
  Future<Credentials?> read();

  /// Stores [credentials], replacing any previous source.
  Future<void> write(Credentials credentials);

  /// Returns the stored M3U source, or null when there is none.
  Future<M3uSource?> readM3u();

  /// Stores [source], replacing any previous source.
  Future<void> writeM3u(M3uSource source);

  /// Deletes the stored source, Xtream or M3U.
  Future<void> clear();
}
