import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:http/http.dart' as http;
import 'package:streamora/features/catalog/domain/m3u_playlist.dart';
import 'package:streamora/shared/user_agent_client.dart';

/// Why a playlist could not be loaded. Carries no URL: playlist URLs
/// embed credentials and must never reach logs or error messages.
enum M3uLoadFailureKind {
  /// The URL is empty, malformed or not http/https.
  invalidUrl,

  /// The server could not be reached.
  network,

  /// The server rejected the playlist URL (401/403).
  unauthorized,

  /// The provider returned a server error (5xx).
  serverError,

  /// The response is not a playlist (for example an HTML page).
  notPlaylist,

  /// The playlist has no playable entries.
  empty,

  /// The playlist is larger than the accepted limits.
  tooLarge,
}

/// Typed playlist load error, safe to show in the UI.
class M3uLoadFailure implements Exception {
  /// Creates a failure of the given [kind].
  const new(this.kind);

  /// What went wrong.
  final M3uLoadFailureKind kind;

  @override
  String toString() => 'M3uLoadFailure(${kind.name})';
}

/// Downloads and parses M3U playlists with safety limits: timeout,
/// size and entry caps, gzip, UTF-8 with a Latin-1 fallback, and
/// parsing off the UI thread for large lists.
class M3uPlaylistLoader {
  /// Creates the loader. [client] is injectable for tests.
  new({http.Client? client}) : _client = client ?? UserAgentClient();

  final http.Client _client;

  /// Longest a playlist download may take.
  static const Duration timeout = Duration(seconds: 30);

  /// Largest accepted playlist download.
  static const int maxBytes = 64 * 1024 * 1024;

  /// Most entries accepted from one playlist.
  static const int maxEntries = 200000;

  /// Downloads the playlist at [url] and parses it.
  ///
  /// Throws [M3uLoadFailure]; the URL never appears in the error.
  Future<M3uPlaylist> load(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const M3uLoadFailure(M3uLoadFailureKind.invalidUrl);
    }
    final bytes = await _download(uri);
    final text = _decode(bytes);
    final playlist = text.length > 512 * 1024
        ? await Isolate.run(() => M3uPlaylist.parse(text, base: uri))
        : M3uPlaylist.parse(text, base: uri);
    if (playlist.entries.length > maxEntries) {
      throw const M3uLoadFailure(M3uLoadFailureKind.tooLarge);
    }
    if (playlist.entries.isEmpty) {
      final looksLikePlaylist =
          text.contains('#EXTM3U') || text.contains('#EXTINF');
      throw M3uLoadFailure(
        looksLikePlaylist
            ? M3uLoadFailureKind.empty
            : M3uLoadFailureKind.notPlaylist,
      );
    }
    return playlist;
  }

  Future<List<int>> _download(Uri uri) async {
    final http.StreamedResponse response;
    try {
      response = await _client.send(http.Request('GET', uri)).timeout(timeout);
    } on Object {
      throw const M3uLoadFailure(M3uLoadFailureKind.network);
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const M3uLoadFailure(M3uLoadFailureKind.unauthorized);
    }
    if (response.statusCode >= 500) {
      throw const M3uLoadFailure(M3uLoadFailureKind.serverError);
    }
    if (response.statusCode != 200) {
      throw const M3uLoadFailure(M3uLoadFailureKind.network);
    }
    final bytes = <int>[];
    try {
      await for (final chunk in response.stream.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) {
          throw const M3uLoadFailure(M3uLoadFailureKind.tooLarge);
        }
      }
    } on M3uLoadFailure {
      rethrow;
    } on Object {
      throw const M3uLoadFailure(M3uLoadFailureKind.network);
    }
    return bytes;
  }

  static String _decode(List<int> bytes) {
    var data = bytes;
    if (data.length > 2 && data[0] == 0x1f && data[1] == 0x8b) {
      try {
        data = gzip.decode(data);
      } on Object {
        throw const M3uLoadFailure(M3uLoadFailureKind.notPlaylist);
      }
      if (data.length > maxBytes) {
        throw const M3uLoadFailure(M3uLoadFailureKind.tooLarge);
      }
    }
    try {
      return utf8.decode(data);
    } on FormatException {
      // Older lists in Latin-1/Windows-1252: accents must survive.
      return latin1.decode(data);
    }
  }
}
