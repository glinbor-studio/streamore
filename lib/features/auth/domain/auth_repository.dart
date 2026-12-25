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
  /// There is no network check, so opening the app never waits for the
  /// provider and a temporary failure never asks to sign in again; the
  /// catalog load surfaces the error with retry instead.
  Future<AuthSession?> restore();

  /// Checks that the account of [session] is still accepted.
  ///
  /// Throws `AuthFailure` on error. Only Xtream accounts can be checked.
  Future<void> verify(AuthSession session);

  /// Starts the offline demo session. Nothing is persisted.
  AuthSession startDemo();

  /// Ends the session and deletes stored credentials.
  Future<void> logout();
}
