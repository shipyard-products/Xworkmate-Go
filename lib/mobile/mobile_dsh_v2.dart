import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as hashes;
import 'package:cryptography/cryptography.dart';

/// DSH mobile protocol v2 request and response adapter.
class MobileDshV2 {
  MobileDshV2({
    required String deviceKey,
    required this.keyId,
    this.clockOffset = Duration.zero,
  }) {
    final decoded = _decode(deviceKey);
    if (decoded.length != 32 || keyId.isEmpty) {
      throw const FormatException('无效的 DSH v2 设备凭据');
    }
    final key = SecretKey(decoded);
    _up = _derive(key, 'up');
    _down = _derive(key, 'down');
    _signature = _derive(key, 'sig');
  }

  static final _cipher = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final _signer = Hmac.sha256();
  static final _random = Random.secure();
  final String keyId;
  final Duration clockOffset;
  late final Future<SecretKeyData> _up;
  late final Future<SecretKeyData> _down;
  late final Future<SecretKeyData> _signature;

  static Future<SecretKeyData> _derive(SecretKey key, String use) =>
      _hkdf.deriveKey(secretKey: key, info: utf8.encode('dsh-v2|$use'));

  Future<MobileDshV2Request> prepare({
    required String method,
    required String path,
    required String query,
    Map<String, Object?>? body,
  }) async {
    final timestamp = DateTime.now().add(clockOffset).millisecondsSinceEpoch;
    final nonce = _encodeUrl(List.generate(12, (_) => _random.nextInt(256)));
    var bytes = <int>[];
    if (body != null) {
      final encrypted = await _cipher.encrypt(
        utf8.encode(jsonEncode(body)),
        secretKey: await _up,
        aad: utf8.encode('v2|up|$method|$path'),
      );
      bytes = utf8.encode(
        jsonEncode({'v': 2, 'c': base64.encode(encrypted.concatenation())}),
      );
    }
    final digest = hashes.sha256.convert(bytes);
    final canonical = [
      'v2',
      method,
      path,
      query,
      timestamp,
      nonce,
      digest,
    ].join('\n');
    final mac = await _signer.calculateMac(
      utf8.encode(canonical),
      secretKey: await _signature,
    );
    return MobileDshV2Request._(
      path: path,
      method: method,
      timestamp: timestamp,
      nonce: nonce,
      bytes: bytes,
      headers: {
        'X-Dsh-Proto': '2',
        'X-Dsh-Key-Id': keyId,
        'X-Dsh-Ts': timestamp.toString(),
        'X-Dsh-Nonce': nonce,
        'X-Dsh-Sig': _encodeUrl(mac.bytes),
      },
    );
  }

  Future<Map<String, dynamic>> response(
    MobileDshV2Request request,
    Map<String, dynamic> wire,
  ) async {
    final envelope = wire['env'];
    final decoded = await _open(
      envelope is Map<String, dynamic> ? envelope : wire,
      'v2|down|${request.method}|${request.path}|${request.timestamp}|${request.nonce}',
    );
    if (envelope is Map<String, dynamic>) {
      return {
        'ok': wire['ok'] == true,
        'revision': wire['revision'],
        'generatedAt': wire['generatedAt'],
        'stale': wire['stale'] == true,
        ...decoded,
      };
    }
    return decoded;
  }

  Future<Map<String, dynamic>> event(
    MobileDshV2Request request,
    Map<String, dynamic> wire,
    int frameNumber,
  ) => _open(
    wire,
    'v2|down|sse|${request.path}|${request.timestamp}|${request.nonce}|$frameNumber',
  );

  Future<Map<String, dynamic>> _open(
    Map<String, dynamic> wire,
    String aad,
  ) async {
    if (wire['v'] != 2 ||
        wire['n'] is! String ||
        wire['c'] is! String ||
        wire['z'] != null) {
      throw const FormatException('无效的 DSH v2 响应信封');
    }
    final nonce = _decode(wire['n'] as String);
    final data = base64.decode(wire['c'] as String);
    if (nonce.length != 12 || data.length < 16) {
      throw const FormatException('无效的 DSH v2 响应长度');
    }
    final decrypted = await _cipher.decrypt(
      SecretBox(
        data.sublist(0, data.length - 16),
        nonce: nonce,
        mac: Mac(data.sublist(data.length - 16)),
      ),
      secretKey: await _down,
      aad: utf8.encode(aad),
    );
    final value = jsonDecode(utf8.decode(decrypted));
    if (value is! Map<String, dynamic>) {
      throw const FormatException('无效的 DSH v2 响应正文');
    }
    return value;
  }

  static List<int> _decode(String value) =>
      base64Url.decode(base64Url.normalize(value));
  static String _encodeUrl(List<int> value) =>
      base64Url.encode(value).replaceAll('=', '');
}

class MobileDshV2Request {
  const MobileDshV2Request._({
    required this.path,
    required this.method,
    required this.timestamp,
    required this.nonce,
    required this.bytes,
    required this.headers,
  });

  final String path;
  final String method;
  final int timestamp;
  final String nonce;
  final List<int> bytes;
  final Map<String, String> headers;
}
