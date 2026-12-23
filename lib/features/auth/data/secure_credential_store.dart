import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:streamora/features/auth/domain/credential_store.dart';
import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

/// [CredentialStore] backed by the platform secure storage.
class SecureCredentialStore implements CredentialStore {
  /// Creates the store.
  const new([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  static const _server = 'auth.server';
  static const _m3uPlaylistUrl = 'auth.m3u.playlist_url';
  static const _m3uEpgUrl = 'auth.m3u.epg_url';
  static const _username = 'auth.username';
  static const _password = 'auth.password';

  @override
  Future<Credentials?> read() async {
    final server = await _storage.read(key: _server);
    final username = await _storage.read(key: _username);
    final password = await _storage.read(key: _password);
    if (server == null || username == null || password == null) return null;
    return Credentials(server: server, username: username, password: password);
  }

  @override
  Future<void> write(Credentials credentials) async {
    await _storage.write(key: _server, value: credentials.server);
    await _storage.write(key: _username, value: credentials.username);
    await _storage.write(key: _password, value: credentials.password);
    // One source at a time: an explicit Xtream login replaces M3U.
    await _storage.delete(key: _m3uPlaylistUrl);
    await _storage.delete(key: _m3uEpgUrl);
  }

  @override
  Future<M3uSource?> readM3u() async {
    final playlistUrl = await _storage.read(key: _m3uPlaylistUrl);
    if (playlistUrl == null || playlistUrl.isEmpty) return null;
    final epgUrl = await _storage.read(key: _m3uEpgUrl);
    return M3uSource(
      playlistUrl: playlistUrl,
      epgUrl: (epgUrl == null || epgUrl.isEmpty) ? null : epgUrl,
    );
  }

  @override
  Future<void> writeM3u(M3uSource source) async {
    await _storage.write(key: _m3uPlaylistUrl, value: source.playlistUrl);
    if (source.epgUrl == null) {
      await _storage.delete(key: _m3uEpgUrl);
    } else {
      await _storage.write(key: _m3uEpgUrl, value: source.epgUrl);
    }
    // One source at a time: an explicit M3U login replaces Xtream.
    await _storage.delete(key: _server);
    await _storage.delete(key: _username);
    await _storage.delete(key: _password);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _server);
    await _storage.delete(key: _username);
    await _storage.delete(key: _password);
    await _storage.delete(key: _m3uPlaylistUrl);
    await _storage.delete(key: _m3uEpgUrl);
  }
}
