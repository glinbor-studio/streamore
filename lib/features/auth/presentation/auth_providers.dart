import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:streamora/features/auth/data/phone_sign_in_server.dart';
import 'package:streamora/features/auth/data/secure_credential_store.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';
import 'package:streamora/features/auth/domain/phone_sign_in.dart';
import 'package:streamora/features/auth/domain/url_normalizer.dart';
import 'package:streamora/shared/perf/perf_metrics.dart';

/// The [AuthRepository] used by the app. Override in tests.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => const XtreamAuthRepository(store: SecureCredentialStore()),
);

/// Whether the app runs on a television, where typing is slow and the
/// account can be typed in the phone instead.
final televisionProvider = FutureProvider<bool>((ref) => false);

/// Opens the page to type the account in the phone. Override in tests.
final phoneSignInStarterProvider = Provider<PhoneSignInStarter>(
  (ref) => startPhoneSignIn,
);

/// Holds the current [AuthSession] (null when logged out).
final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

/// Wait before asking again about an account the provider has just
/// rejected at startup. Override in tests.
final sessionRecheckDelayProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

/// Controls login, demo and logout.
class AuthController extends AsyncNotifier<AuthSession?> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  /// Why the stored account was turned away in this launch, so the
  /// sign-in screen can explain it; null when it was not.
  AuthFailureType? get rejection => _rejection;
  AuthFailureType? _rejection;

  @override
  Future<AuthSession?> build() async {
    final session = await _repo.restore();
    perfMark('streamora.session.restored');
    if (session != null) unawaited(_verify(session));
    return session;
  }

  /// Checks the restored account while the app is already usable. Only
  /// two rejections in a row end the session, so a provider that fails
  /// once never interrupts the user; with no network or a provider
  /// failure the user stays in.
  Future<void> _verify(AuthSession session) async {
    // The session must be published before it can be withdrawn.
    await future;
    if (await _rejectionOf(session) == null || !ref.mounted) return;
    await Future<void>.delayed(ref.read(sessionRecheckDelayProvider));
    if (!ref.mounted || !identical(state.value, session)) return;
    final rejection = await _rejectionOf(session);
    if (rejection == null || !ref.mounted) return;
    if (!identical(state.value, session)) return;
    _rejection = rejection;
    state = const AsyncData(null);
  }

  /// Why the provider turns the account away, or null when it accepts it
  /// or the answer says nothing about the account.
  Future<AuthFailureType?> _rejectionOf(AuthSession session) async {
    try {
      await _repo.verify(session);
    } on AuthFailure catch (failure) {
      return switch (failure.type) {
        AuthFailureType.unauthorized ||
        AuthFailureType.expiredAccount => failure.type,
        _ => null,
      };
    } on Object {
      return null;
    }
    return null;
  }

  /// Logs in with raw form values. Returns the failure, or null on success.
  Future<AuthFailure?> login({
    required String server,
    required String username,
    required String password,
  }) async {
    final normalized = UrlNormalizer.normalize(server);
    if (normalized == null) {
      return const AuthFailure(AuthFailureType.invalidUrl);
    }
    try {
      final session = await _repo.login(
        Credentials(
          server: normalized,
          username: username.trim(),
          password: password,
        ),
      );
      state = AsyncData(session);
      return null;
    } on AuthFailure catch (failure) {
      return failure;
    } on Object {
      return const AuthFailure(AuthFailureType.unknown);
    }
  }

  /// Logs in with an M3U playlist URL and an optional guide URL.
  /// Returns the failure, or null on success.
  Future<AuthFailure?> loginM3u({
    required String playlistUrl,
    String epgUrl = '',
  }) async {
    final playlist = playlistUrl.trim();
    final epg = epgUrl.trim();
    if (!_isHttpUrl(playlist) || (epg.isNotEmpty && !_isHttpUrl(epg))) {
      return const AuthFailure(AuthFailureType.invalidUrl);
    }
    try {
      final session = await _repo.loginM3u(
        M3uSource(playlistUrl: playlist, epgUrl: epg.isEmpty ? null : epg),
      );
      state = AsyncData(session);
      return null;
    } on AuthFailure catch (failure) {
      return failure;
    } on Object {
      return const AuthFailure(AuthFailureType.unknown);
    }
  }

  static bool _isHttpUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  /// Enters the offline demo session.
  void startDemo() => state = AsyncData(_repo.startDemo());

  /// Logs out and returns to the login screen.
  Future<void> logout() async {
    await _repo.logout();
    _rejection = null;
    state = const AsyncData(null);
  }
}
