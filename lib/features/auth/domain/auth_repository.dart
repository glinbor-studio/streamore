import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

/// Authentication operations used by the presentation layer.
abstract interface class AuthRepository {
  /// Validates [credentials] against the server and stores them.
  ///
  /// Throws `AuthFailure` on error.
  Future<AuthSession> login(Credentials credentials);

  /// Validates [source] by downloading its playlist and stores it.
  ///
  /// Throws `AuthFailure` on error.
  Future<AuthSession> loginM3u(M3uSource source);

  /// Restores a previous session from the stored source, or null.
  /// A stored M3U session restores without a network check, so a
  /// temporary provider failure never deletes it; the catalog load
  /// surfaces the error with retry instead.
  Future<AuthSession?> restore();

  /// Starts the offline demo session. Nothing is persisted.
  AuthSession startDemo();

  /// Ends the session and deletes stored credentials.
  Future<void> logout();
}
