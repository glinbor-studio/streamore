import 'package:meta/meta.dart';

/// An M3U playlist source: the playlist URL and an optional manual
/// guide URL. Both can embed credentials and are treated as secrets.
@immutable
class M3uSource {
  /// Creates a source.
  const new({required this.playlistUrl, this.epgUrl});

  /// Playlist URL (`http` or `https`).
  final String playlistUrl;

  /// Manual XMLTV guide URL; wins over the playlist header one.
  final String? epgUrl;

  @override
  bool operator ==(Object other) =>
      other is M3uSource &&
      other.playlistUrl == playlistUrl &&
      other.epgUrl == epgUrl;

  @override
  int get hashCode => Object.hash(playlistUrl, epgUrl);

  /// Never prints the URLs: they can embed credentials.
  @override
  String toString() => 'M3uSource(***)';
}

/// Validates an [M3uSource] by downloading and parsing its playlist
/// before a session is created. Throws `AuthFailure` on error. Wired
/// in the app composition, where the catalog loader is known.
typedef M3uPlaylistValidator = Future<void> Function(M3uSource source);
