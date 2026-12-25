import 'package:streamora/features/auth/data/xtream_account_checker.dart';
import 'package:streamora/features/auth/domain/auth_failure.dart';
import 'package:streamora/features/auth/domain/auth_repository.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/domain/credential_store.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

/// Auth repository for Xtream accounts, M3U playlists and the
/// offline demo session.
class XtreamAuthRepository implements AuthRepository {
  /// Creates the repository. `validateM3u` downloads and parses the
  /// playlist before an M3U session is created; the app composition
  /// wires the real loader.
  const new({
    required this._store,
    this._checker = checkXtreamAccount,
    this._validateM3u,
  });

  final CredentialStore _store;
  final AccountChecker _checker;
  final M3uPlaylistValidator? _validateM3u;

  @override
  Future<AuthSession> login(Credentials credentials) async {
    await _checker(credentials);
    await _store.write(credentials);
    return XtreamSession(credentials);
  }

  @override
  Future<AuthSession> loginM3u(M3uSource source) async {
    final validate = _validateM3u;
    if (validate == null) {
      throw const AuthFailure(AuthFailureType.unknown);
    }
    await validate(source);
    await _store.writeM3u(source);
    return M3uSession(source);
  }

  @override
  Future<AuthSession?> restore() async {
    final m3u = await _store.readM3u();
    if (m3u != null) return M3uSession(m3u);
    final credentials = await _store.read();
    return credentials == null ? null : XtreamSession(credentials);
  }

  @override
  Future<void> verify(AuthSession session) async {
    if (session is XtreamSession) await _checker(session.credentials);
  }

  @override
  AuthSession startDemo() => const DemoSession();

  @override
  Future<void> logout() => _store.clear();
}
