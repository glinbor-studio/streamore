import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Opens what [phoneSignInCipherScript] sealed with [code]; null when the
/// code is another one or the message has been changed.
///
/// Browsers only offer their own encryption over HTTPS, which a page in the
/// home network cannot have without a certificate warning. So the page uses
/// HMAC-SHA256 both to encrypt (counter mode) and to authenticate.
String? openSealed(String code, String body) {
  try {
    final message = jsonDecode(body) as Map<String, Object?>;
    List<int> field(String name) => base64Decode(message[name]! as String);
    final nonce = field('iv');
    final sealed = field('data');
    if (nonce.length != 16) return null;
    if (!_same(_tag(code, nonce, sealed), field('tag'))) return null;
    return utf8.decode(_crypt(code, nonce, sealed));
  } on Object {
    return null;
  }
}

/// Seals [text] with [code], as [phoneSignInCipherScript] does in the page.
String seal(String code, String text) {
  final random = Random.secure();
  final nonce = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  final sealed = _crypt(code, nonce, utf8.encode(text));
  return jsonEncode({
    'iv': base64Encode(nonce),
    'data': base64Encode(sealed),
    'tag': base64Encode(_tag(code, nonce, sealed)),
  });
}

List<int> _tag(String code, List<int> nonce, List<int> sealed) => _mac(
  _mac(utf8.encode(code), utf8.encode('streamore-authenticate')),
  [...nonce, ...sealed],
);

/// Encrypts, or decrypts what is encrypted.
Uint8List _crypt(String code, List<int> nonce, List<int> data) {
  final key = _mac(utf8.encode(code), utf8.encode('streamore-encrypt'));
  final out = Uint8List(data.length);
  for (var i = 0; i < data.length; i += 32) {
    final counter = ByteData(4)..setUint32(0, i ~/ 32);
    final block = _mac(key, [...nonce, ...counter.buffer.asUint8List()]);
    for (var j = i; j < data.length && j < i + 32; j++) {
      out[j] = data[j] ^ block[j - i];
    }
  }
  return out;
}

List<int> _mac(List<int> key, List<int> data) =>
    Hmac(sha256, key).convert(data).bytes;

/// Compares without revealing where the first difference is.
bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}

/// Defines `seal(code, text)` in the page.
const phoneSignInCipherScript = '''
const K = new Uint32Array([
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2]);
function sha256(bytes) {
  const size = ((bytes.length + 8 >> 6) + 1) * 64;
  const padded = new Uint8Array(size);
  padded.set(bytes);
  padded[bytes.length] = 0x80;
  const view = new DataView(padded.buffer);
  view.setUint32(size - 4, bytes.length * 8);
  const h = new Uint32Array([0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,
    0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]);
  const w = new Uint32Array(64);
  const rotate = (x, n) => x >>> n | x << 32 - n;
  for (let at = 0; at < size; at += 64) {
    for (let i = 0; i < 16; i++) w[i] = view.getUint32(at + i * 4);
    for (let i = 16; i < 64; i++) {
      const x = w[i - 15], y = w[i - 2];
      w[i] = w[i - 16] + w[i - 7] + (rotate(x, 7) ^ rotate(x, 18) ^ x >>> 3) +
        (rotate(y, 17) ^ rotate(y, 19) ^ y >>> 10);
    }
    let [a, b, c, d, e, f, g, j] = h;
    for (let i = 0; i < 64; i++) {
      const t = j + (rotate(e, 6) ^ rotate(e, 11) ^ rotate(e, 25)) + (e & f ^ ~e & g) + K[i] + w[i] | 0;
      const u = (rotate(a, 2) ^ rotate(a, 13) ^ rotate(a, 22)) + (a & b ^ a & c ^ b & c) | 0;
      j = g; g = f; f = e; e = d + t | 0; d = c; c = b; b = a; a = t + u | 0;
    }
    [a, b, c, d, e, f, g, j].forEach((value, i) => h[i] += value);
  }
  const out = new DataView(new ArrayBuffer(32));
  h.forEach((value, i) => out.setUint32(i * 4, value));
  return new Uint8Array(out.buffer);
}
function join(...parts) {
  const out = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0));
  let at = 0;
  for (const part of parts) { out.set(part, at); at += part.length; }
  return out;
}
function mac(key, data) {
  const block = new Uint8Array(64);
  block.set(key.length > 64 ? sha256(key) : key);
  return sha256(join(block.map(x => x ^ 0x5c), sha256(join(block.map(x => x ^ 0x36), data))));
}
function base64(bytes) {
  let text = '';
  for (const byte of bytes) text += String.fromCharCode(byte);
  return btoa(text);
}
function seal(code, text) {
  const utf8 = value => new TextEncoder().encode(value);
  const secret = utf8(code), data = utf8(text);
  const key = mac(secret, utf8('streamore-encrypt'));
  const iv = crypto.getRandomValues(new Uint8Array(16));
  for (let i = 0; i < data.length; i += 32) {
    const counter = new Uint8Array(4);
    new DataView(counter.buffer).setUint32(0, i / 32);
    const block = mac(key, join(iv, counter));
    for (let j = i; j < data.length && j < i + 32; j++) data[j] ^= block[j - i];
  }
  const tag = mac(mac(secret, utf8('streamore-authenticate')), join(iv, data));
  return JSON.stringify({ iv: base64(iv), data: base64(data), tag: base64(tag) });
}
''';
