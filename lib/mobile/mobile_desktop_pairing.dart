import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'mobile_host_catalog.dart';

class MobileDesktopInvite {
  const MobileDesktopInvite._({
    required this.name,
    required this.hostInstanceId,
    required this.endpoints,
    required String ticket,
  }) : _ticket = ticket;

  final String name;
  final String hostInstanceId;
  final List<Uri> endpoints;
  final String _ticket;

  static MobileDesktopInvite? parse(String input) {
    if (input.length > 8192) return null;
    try {
      final uri = Uri.parse(input.trim());
      if (uri.scheme != 'dshpair' ||
          uri.host != 'v1' ||
          uri.hasPort ||
          uri.userInfo.isNotEmpty ||
          uri.path.isNotEmpty ||
          uri.hasFragment) {
        return null;
      }
      final data = uri.queryParametersAll['data'];
      if (data == null ||
          data.length != 1 ||
          uri.queryParametersAll.length != 1) {
        return null;
      }
      final decoded = jsonDecode(data.single);
      if (decoded is! Map<String, dynamic> ||
          decoded['type'] != 'dsh-pair' ||
          decoded['version'] != 1 ||
          decoded['proto'] != 2) {
        return null;
      }
      final instance = decoded['instanceId'];
      final ticket = decoded['ticket'];
      if (instance is! String ||
          !RegExp(r'^[A-Za-z0-9._:-]{1,128}$').hasMatch(instance) ||
          ticket is! String ||
          !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(ticket)) {
        return null;
      }
      final urls = decoded['lanUrls'];
      final endpoints = <Uri>{};
      if (urls is List) {
        for (final candidate in urls.whereType<String>()) {
          final endpoint = Uri.tryParse(candidate);
          if (endpoint != null && isDesktopLanEndpoint(endpoint)) {
            endpoints.add(endpoint.replace(path: ''));
          }
        }
      }
      final name = decoded['name'];
      return MobileDesktopInvite._(
        name: name is String && name.trim().isNotEmpty && name.length <= 128
            ? name.trim()
            : 'DSH 桌面主机',
        hostInstanceId: instance,
        endpoints: List.unmodifiable(endpoints),
        ticket: ticket,
      );
    } on FormatException {
      return null;
    }
  }
}

class MobileDesktopPairingResult {
  const MobileDesktopPairingResult({
    required this.endpoint,
    required this.name,
    required this.hostInstanceId,
    required this.credential,
    required this.deviceKey,
    required this.keyId,
    required this.serverTime,
  });

  final Uri endpoint;
  final String name;
  final String hostInstanceId;
  final String credential;
  final String deviceKey;
  final String keyId;
  final int serverTime;
}

class MobileDesktopPairingException implements Exception {
  const MobileDesktopPairingException(this.message);

  final String message;
}

typedef MobileDesktopPairExchange =
    Future<MobileDesktopPairingResult> Function(
      MobileDesktopInvite invite,
      Uri endpoint,
    );

/// Sends an authenticated protocol-v2 exchange without exposing the QR ticket.
Future<MobileDesktopPairingResult> exchangeMobileDesktopPairing(
  MobileDesktopInvite invite,
  Uri endpoint, {
  http.Client? client,
}) async {
  if (!invite.endpoints.contains(endpoint)) {
    throw const MobileDesktopPairingException('请选择配对码所列的局域网地址。');
  }
  final aad = utf8.encode('pair|v2|${invite.hostInstanceId}');
  final pairKey = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
    secretKey: SecretKey(base64Url.decode(base64Url.normalize(invite._ticket))),
    nonce: utf8.encode(invite.hostInstanceId),
    info: utf8.encode('dsh-pair-v2'),
  );
  final random = Random.secure();
  final deviceKey = base64Url
      .encode(List<int>.generate(32, (_) => random.nextInt(256)))
      .replaceAll('=', '');
  final keyId = List.generate(
    8,
    (_) => random.nextInt(256),
  ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  final platform = Platform.isIOS
      ? 'ios'
      : (Platform.isAndroid ? 'android' : Platform.operatingSystem);
  final plain = utf8.encode(
    jsonEncode({
      'device': {'name': 'XWorkmate', 'platform': platform},
      'deviceKey': deviceKey,
      'keyId': keyId,
    }),
  );
  final cipher = AesGcm.with256bits();
  final sealed = await cipher.encrypt(plain, secretKey: pairKey, aad: aad);
  final request = http.Request('POST', endpoint.replace(path: '/__lan_pair'))
    ..followRedirects = false
    ..headers['Content-Type'] = 'application/json'
    ..body = jsonEncode({
      'proto': 2,
      'instanceId': invite.hostInstanceId,
      'sealed': base64.encode(sealed.concatenation()),
    });

  final transport =
      client ?? IOClient(HttpClient()..findProxy = (_) => 'DIRECT');
  try {
    const timeout = Duration(seconds: 12);
    final response = await transport.send(request).timeout(timeout);
    if (response.statusCode != 200) {
      throw MobileDesktopPairingException(
        response.statusCode == 429
            ? '主机限制了配对频率，请稍后扫描桌面当前的配对码。'
            : '主机未批准配对。请核对地址、桌面配对策略并重新扫码。',
      );
    }
    Future<List<int>> readReply() async {
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > 64 * 1024) {
          throw const FormatException('oversized pairing response');
        }
        bytes.addAll(chunk);
      }
      return bytes;
    }

    final bodyBytes = await readReply().timeout(timeout);
    final envelope = jsonDecode(utf8.decode(bodyBytes));
    if (envelope is! Map ||
        envelope['ok'] != true ||
        envelope['proto'] != 2 ||
        envelope['sealed'] is! String) {
      throw const FormatException('invalid pairing envelope');
    }
    final box = SecretBox.fromConcatenation(
      base64.decode(envelope['sealed'] as String),
      nonceLength: 12,
      macLength: 16,
    );
    final reply = await cipher.decrypt(box, secretKey: pairKey, aad: aad);
    final payload = jsonDecode(utf8.decode(reply));
    if (payload is! Map ||
        payload['ok'] != true ||
        payload['proto'] != 2 ||
        payload['instanceId'] != invite.hostInstanceId ||
        payload['deviceCredential'] is! String ||
        (payload['deviceCredential'] as String).trim().isEmpty ||
        payload['serverTime'] is! int) {
      throw const FormatException('invalid paired device');
    }
    return MobileDesktopPairingResult(
      endpoint: endpoint,
      name: invite.name,
      hostInstanceId: invite.hostInstanceId,
      credential: payload['deviceCredential'] as String,
      deviceKey: deviceKey,
      keyId: keyId,
      serverTime: payload['serverTime'] as int,
    );
  } on MobileDesktopPairingException {
    rethrow;
  } on TimeoutException {
    throw const MobileDesktopPairingException('连接主机超时，请确认手机和电脑位于同一局域网。');
  } catch (_) {
    throw const MobileDesktopPairingException('无法验证主机的加密配对回包。请检查连接后重新扫描。');
  } finally {
    if (client == null) transport.close();
  }
}
