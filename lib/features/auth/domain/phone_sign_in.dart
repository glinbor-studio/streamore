/// Account details typed in the phone.
class PhoneAccount {
  /// Creates the details of an Xtream account.
  const new xtream({
    required this.server,
    required this.username,
    required this.password,
  }) : m3u = false,
       playlistUrl = '',
       epgUrl = '';

  /// Creates the details of an M3U playlist.
  const new m3u({required this.playlistUrl, this.epgUrl = ''})
    : m3u = true,
      server = '',
      username = '',
      password = '';

  /// Whether it is an M3U playlist instead of an Xtream account.
  final bool m3u;

  /// Xtream server, as typed.
  final String server;

  /// Xtream user name.
  final String username;

  /// Xtream password.
  final String password;

  /// Address of the M3U playlist.
  final String playlistUrl;

  /// Address of the guide, or empty.
  final String epgUrl;
}

/// Checks an account and returns what is wrong with it, or null when it
/// has been accepted.
typedef PhoneAccountHandler = Future<String?> Function(PhoneAccount account);

/// Opens the page for the phone; null when there is no home network.
///
/// With a value in [m3u] only that kind of account is accepted.
typedef PhoneSignInStarter = Future<PhoneSignInSession?> Function({
  required PhoneAccountHandler onAccount,
  required void Function() onExpired,
  bool? m3u,
});

/// A page open in the home network, waiting for one account.
abstract interface class PhoneSignInSession {
  /// Address of the page, without the code.
  String get address;

  /// One-time code. It is also the key that protects the account, so it is
  /// only shown on the television and never sent.
  String get code;

  /// Closes the page.
  Future<void> close();
}
