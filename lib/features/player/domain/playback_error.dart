/// Message shown when the cause of a playback error is unknown.
const genericPlaybackError = 'No se pudo reproducir esta emisión.';

/// Why playback failed, as far as the player's error text tells.
///
/// The source failover policy acts on this: a denied, missing or
/// unrecognised source is skipped, a lost connection is retried.
enum PlaybackErrorKind {
  /// The provider refused the connection (401/403).
  denied,

  /// The provider does not have the content (404).
  missing,

  /// The connection to the provider was lost or never opened.
  connection,

  /// The stream format or codec is not supported.
  format,

  /// Anything else.
  unknown,
}

final _denied = RegExp(
  r'forbidden|unauthorized|access denied|(?:error|returned) (?:401|403)\b',
  caseSensitive: false,
);
final _missing = RegExp(
  r'not found|(?:error|returned) 404\b',
  caseSensitive: false,
);
final _connection = RegExp(
  '^tcp:|timed out|timeout|connection|connect|network|broken pipe|'
  'host lookup|name resolution',
  caseSensitive: false,
);
final _format = RegExp(
  'recognize file format|codec|unsupported',
  caseSensitive: false,
);

/// Classifies the text the player reports on an error.
///
/// Status codes only count when the text presents them as a status
/// ("error 404", "returned 403"): a bare number may be part of the
/// stream URL, which carries the account's credentials.
PlaybackErrorKind classifyPlaybackError(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return PlaybackErrorKind.unknown;
  if (_denied.hasMatch(text)) return PlaybackErrorKind.denied;
  if (_missing.hasMatch(text)) return PlaybackErrorKind.missing;
  if (_connection.hasMatch(text)) return PlaybackErrorKind.connection;
  if (_format.hasMatch(text)) return PlaybackErrorKind.format;
  return PlaybackErrorKind.unknown;
}

/// Plain-language cause for the text the player reports on an error.
///
/// The raw text is never returned: failures often quote the stream URL, and
/// Xtream URLs carry the account's username and password.
String describePlaybackError(String? raw) =>
    switch (classifyPlaybackError(raw)) {
      PlaybackErrorKind.denied => 'El proveedor rechazó la conexión.',
      PlaybackErrorKind.missing => 'El proveedor no tiene este contenido.',
      PlaybackErrorKind.connection => 'Se perdió la conexión con el proveedor.',
      PlaybackErrorKind.format => 'El formato de este vídeo no es compatible.',
      PlaybackErrorKind.unknown => genericPlaybackError,
    };
