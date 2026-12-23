import 'package:streamora/features/auth/domain/credentials.dart';
import 'package:streamora/features/auth/domain/m3u_source.dart';

/// The current authenticated context of the app.
sealed class AuthSession {
  const new();
}

/// Session backed by a real Xtream account.
final class XtreamSession extends AuthSession {
  /// Creates an Xtream session.
  const new(this.credentials);

  /// Credentials of the account.
  final Credentials credentials;
}

/// Session backed by an M3U playlist URL.
final class M3uSession extends AuthSession {
  /// Creates an M3U session.
  const new(this.source);

  /// Playlist source of the session.
  final M3uSource source;
}

/// Offline demo session with bundled content.
final class DemoSession extends AuthSession {
  /// Creates a demo session.
  const new();
}
