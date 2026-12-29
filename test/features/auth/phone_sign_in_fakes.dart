import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:streamora/features/auth/domain/phone_sign_in.dart';

/// Does what the page does in the phone, to talk to the real server.
String sealForTest(String code, Map<String, Object?> account) {
  List<int> mac(List<int> key, List<int> data) =>
      Hmac(sha256, key).convert(data).bytes;
  final secret = utf8.encode(code);
  final encryption = mac(secret, utf8.encode('streamore-encrypt'));
  final authentication = mac(secret, utf8.encode('streamore-authenticate'));
  final iv = List.generate(16, (i) => i);
  final plain = utf8.encode(jsonEncode(account));
  final data = Uint8List(plain.length);
  for (var i = 0; i < plain.length; i += 32) {
    final counter = i ~/ 32;
    final block = mac(encryption, [
      ...iv,
      counter >> 24 & 255,
      counter >> 16 & 255,
      counter >> 8 & 255,
      counter & 255,
    ]);
    for (var j = i; j < plain.length && j < i + 32; j++) {
      data[j] = plain[j] ^ block[j - i];
    }
  }
  return jsonEncode({
    'iv': base64Encode(iv),
    'data': base64Encode(data),
    'tag': base64Encode(mac(authentication, [...iv, ...data])),
  });
}

/// Stands in for the local page: the test plays the phone.
class FakePhoneSignIn implements PhoneSignInSession {
  /// Whether the television has a home network.
  bool network = true;

  /// How many times the page has been opened and closed.
  int starts = 0;
  int closes = 0;
  bool? m3u;
  late PhoneAccountHandler send;
  late void Function() expire;

  Future<PhoneSignInSession?> start({
    required PhoneAccountHandler onAccount,
    required void Function() onExpired,
    bool? m3u,
  }) async {
    starts++;
    this.m3u = m3u;
    send = onAccount;
    expire = onExpired;
    return network ? this : null;
  }

  @override
  String get address => 'http://192.168.1.20:41234';

  @override
  String get code => 'ABCD-EFGH-JKMN';

  @override
  Future<void> close() async => closes++;
}
