import 'package:streamora/features/auth/domain/credential_store.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

/// In-memory [CredentialStore] for tests.
class FakeCredentialStore implements CredentialStore {
  Credentials? stored;
  M3uSource? storedM3u;

  @override
  Future<Credentials?> read() async => stored;

  @override
  Future<void> write(Credentials credentials) async {
    stored = credentials;
    storedM3u = null;
  }

  @override
  Future<M3uSource?> readM3u() async => storedM3u;

  @override
  Future<void> writeM3u(M3uSource source) async {
    storedM3u = source;
    stored = null;
  }

  @override
  Future<void> clear() async {
    stored = null;
    storedM3u = null;
  }
}
