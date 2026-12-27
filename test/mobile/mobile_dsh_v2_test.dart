import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xworkmate/mobile/mobile_dsh_v2.dart';

Future<Map<String, dynamic>> _verifyOnHost(
  MobileDshV2Request request,
  String deviceKey,
) async {
  final process = await Process.start('node', [
    '-e',
    r"""
const fs = require('node:fs');
const { openRequest, sealResponse, wrapper } =
    require('./dsh-distro/packages/dsh-mobile-plugin/lib/shared/e2ee-request');
const { seal, sseAad } =
    require('./dsh-distro/packages/dsh-mobile-plugin/lib/shared/e2ee');
const sample = JSON.parse(fs.readFileSync(0, 'utf8'));
const req = { method: sample.method, url: sample.url, headers: sample.headers };
const opened = openRequest(req, { keyFor: (id) =>
    id === 'fixture-key' ? { deviceKey: sample.deviceKey } : null
}, Buffer.from(sample.bytes, 'base64'));
if (!opened.ok) throw Error(opened.code);
const payload = sample.method === 'GET'
  ? { ok: true, revision: 'r1', generatedAt: 12, items: [{ sessionId: 's1' }] }
  : { ok: true, accepted: true };
const frame = (number) => wrapper(seal(opened.keys.down,
    Buffer.from(JSON.stringify({ type: 'session/heartbeat', frame: number })),
    sseAad(sample.path, opened.req.ts, opened.req.nonce, number)));
process.stdout.write(JSON.stringify({
  body: opened.body,
  response: sealResponse(req, { statusCode: 200 }, opened.keys, opened.req, payload),
  first: frame(1),
  second: frame(2)
}));
""",
  ]);
  process.stdin.write(
    jsonEncode({
      'method': request.method,
      'path': request.path,
      'url': '/host-prefix${request.path}?sessionId=s1&lastSeq=4',
      'headers': request.headers,
      'bytes': base64.encode(request.bytes),
      'deviceKey': deviceKey,
    }),
  );
  await process.stdin.close();
  final stdout = process.stdout.transform(utf8.decoder).join();
  final stderr = process.stderr.transform(utf8.decoder).join();
  expect(await process.exitCode, 0, reason: await stderr);
  return jsonDecode(await stdout) as Map<String, dynamic>;
}

void main() {
  final key = base64Url.encode(List<int>.generate(32, (i) => i));
  final protocol = MobileDshV2(deviceKey: key, keyId: 'fixture-key');

  test(
    'interoperates with upstream signed POST, response and numbered frames',
    () async {
      final request = await protocol.prepare(
        method: 'POST',
        path: '/api/mobile/v1/session/send',
        query: '?sessionId=s1&lastSeq=4',
        body: {'content': '中文正文'},
      );
      final host = await _verifyOnHost(request, key);
      expect(host['body'], {'content': '中文正文'});
      expect(await protocol.response(request, host['response']), {
        'ok': true,
        'accepted': true,
      });
      expect(await protocol.event(request, host['first'], 1), {
        'type': 'session/heartbeat',
        'frame': 1,
      });
      expect(await protocol.event(request, host['second'], 2), {
        'type': 'session/heartbeat',
        'frame': 2,
      });
    },
  );

  test(
    'reads upstream authenticated session list metadata and items',
    () async {
      final request = await protocol.prepare(
        method: 'GET',
        path: '/api/mobile/v1/sessions',
        query: '?sessionId=s1&lastSeq=4',
      );
      expect(request.bytes, isEmpty);
      final host = await _verifyOnHost(request, key);
      final decoded = await protocol.response(request, host['response']);
      expect(decoded['ok'], true);
      expect(decoded['revision'], 'r1');
      expect(decoded['items'], [
        {'sessionId': 's1'},
      ]);
    },
  );
}
