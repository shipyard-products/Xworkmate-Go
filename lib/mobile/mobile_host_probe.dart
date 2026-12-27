import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'mobile_host_catalog.dart';

typedef MobileHostProbe =
    Future<void> Function(Uri endpoint, String credential);

class MobileHostProbeException implements Exception {
  const MobileHostProbeException(this.message);

  final String message;
}

/// Checks authenticated DSH access before storing a new host profile.
Future<void> probeMobileHost(
  Uri endpoint,
  String credential, {
  http.Client? client,
}) async {
  if (!validateMobileHostEndpoint(endpoint).isValid || credential.isEmpty) {
    throw const MobileHostProbeException('需要安全的主机地址和有效的主机设备凭据。');
  }
  final transport = client ?? http.Client();
  try {
    final uri = endpoint.replace(
      path:
          '${endpoint.path.replaceFirst(RegExp(r'/+$'), '')}/api/mobile/v1/sessions',
    );
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $credential'
      ..headers['Accept'] = 'application/json';
    final response = await transport
        .send(request)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const MobileHostProbeException('主机拒绝访问，请确认设备凭据和会话读取权限。');
    }
    if (response.isRedirect || response.statusCode == 404) {
      throw const MobileHostProbeException(
        '该地址未提供 DSH Mobile API。请核对主机的 HTTPS 地址、代理路径和移动插件状态。',
      );
    }
    if (response.statusCode != 200) {
      throw const MobileHostProbeException('无法读取 DSH 主机会话，请核对地址与主机状态。');
    }
    final body = await response.stream.bytesToString().timeout(
      const Duration(seconds: 10),
    );
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['ok'] != true || decoded['items'] is! List) {
      throw const MobileHostProbeException('该地址没有返回可识别的 DSH 会话列表。');
    }
  } on TimeoutException {
    throw const MobileHostProbeException('连接主机超时，请检查 Xconnect-one 连通性。');
  } on FormatException {
    throw const MobileHostProbeException('该地址没有返回可识别的 DSH 会话列表。');
  } finally {
    if (client == null) transport.close();
  }
}
