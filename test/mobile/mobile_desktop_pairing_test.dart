import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xworkmate/mobile/mobile_desktop_pairing.dart';
import 'package:xworkmate/mobile/mobile_host_catalog.dart';
import 'package:xworkmate/mobile/mobile_host_sheets.dart';
import 'package:xworkmate/shell/native_bridge.dart';

const _ticket = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8';
const _instance = 'test-host';

// Generated using the repository's Node sealPairResponse implementation.
const _hostReply =
    '{"ok":true,"proto":2,"sealed":"iLtaeBGxg9s9XpI7mLyUC+ZhYrhoj7d9zaLn6/g0/gjMkJjZ5EGPqU3J1OAWZwwU/m6pspEQjmGqsBoW1kGZX/+wAljqFx9MT4tqe1WB897WNuH6hQODVe1j8gt3uFIkz65tz4UGJdsKOBvvDB8I2MeIt0hAtNIQv8gktknJyEZByqsyk1ydo09qInUw"}';

class _TestStore implements ShellSecureStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

String _code({
  int proto = 2,
  List<String> endpoints = const ['http://192.168.1.2:6768'],
}) => Uri(
  scheme: 'dshpair',
  host: 'v1',
  queryParameters: {
    'data': jsonEncode({
      'type': 'dsh-pair',
      'version': 1,
      'proto': proto,
      'name': 'Development Mac',
      'instanceId': _instance,
      'ticket': _ticket,
      'lanUrls': endpoints,
      'relayUrl': 'https://relay.example',
    }),
  },
).toString();

void main() {
  testWidgets(
    'asks before full-access pairing and stores only after confirmation',
    (tester) async {
      final catalog = MobileHostCatalogController(secureStore: _TestStore());
      addTearDown(catalog.dispose);
      var exchanges = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () => showAddXConnectHostDialog(
                  context: context,
                  catalog: catalog,
                  scan: (_) async => _code(),
                  exchange: (invite, endpoint) async {
                    exchanges++;
                    return MobileDesktopPairingResult(
                      endpoint: endpoint,
                      name: invite.name,
                      hostInstanceId: invite.hostInstanceId,
                      credential: 'fixture-credential',
                      deviceKey: _ticket,
                      keyId: '0123456789abcdef',
                      serverTime: 1780000000000,
                    );
                  },
                  onDesktopPaired: (result) => catalog.addDesktopLanHost(
                    name: result.name,
                    endpoint: result.endpoint,
                    instanceId: result.hostInstanceId,
                    credential: (
                      token: result.credential,
                      deviceKey: result.deviceKey,
                      keyId: result.keyId,
                    ),
                  ),
                ),
                child: const Text('Open'),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final scanner = find.byKey(const Key('mobile_scan_host_code'));
      await tester.tap(scanner);
      await tester.pumpAndSettle();
      expect(find.textContaining('完整主机权限'), findsOneWidget);
      expect(exchanges, 0);
      await tester.tap(find.text('取消').last);
      await tester.pumpAndSettle();
      expect(exchanges, 0);
      expect(catalog.hosts, isEmpty);
      await tester.tap(scanner);
      await tester.pumpAndSettle();
      await tester.tap(find.text('配对 http://192.168.1.2:6768'));
      await tester.pumpAndSettle();
      expect(exchanges, 1);
      expect(catalog.hosts.single.permissionTier, MobilePermissionTier.full);
      expect(catalog.hosts.single.desktopInstanceId, _instance);
    },
  );

  test('accepts only v2 local addresses provisioned by the host', () {
    expect(MobileDesktopInvite.parse(_code(proto: 1)), isNull);
    expect(MobileDesktopInvite.parse('xconnect://join/something'), isNull);
    final invite = MobileDesktopInvite.parse(
      _code(
        endpoints: [
          'http://192.168.1.2:6768',
          'http://192.168.1.2:6768/private',
          'http://127.0.0.1:6768',
          'https://public.example:443',
          'http://169.254.2.4:6768',
        ],
      ),
    )!;
    expect(invite.endpoints.map((endpoint) => endpoint.origin).toList(), [
      'http://192.168.1.2:6768',
      'http://169.254.2.4:6768',
    ]);
  });

  test(
    'encrypts the request and accepts the Node host protocol fixture',
    () async {
      final invite = MobileDesktopInvite.parse(_code())!;
      final endpoint = invite.endpoints.single;
      Map<String, dynamic>? issuedDevice;
      final client = MockClient((request) async {
        expect(request.url.path, '/__lan_pair');
        expect(request.followRedirects, isFalse);
        expect(
          request.headers.keys.map((name) => name.toLowerCase()),
          isNot(contains('authorization')),
        );
        expect(request.body, isNot(contains(_ticket)));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['proto'], 2);
        expect(body['instanceId'], _instance);
        final key = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
          secretKey: SecretKey(base64Url.decode(base64Url.normalize(_ticket))),
          nonce: utf8.encode(_instance),
          info: utf8.encode('dsh-pair-v2'),
        );
        final box = SecretBox.fromConcatenation(
          base64.decode(body['sealed'] as String),
          nonceLength: 12,
          macLength: 16,
        );
        final plain = await AesGcm.with256bits().decrypt(
          box,
          secretKey: key,
          aad: utf8.encode('pair|v2|$_instance'),
        );
        issuedDevice = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
        return http.Response(_hostReply, 200);
      });
      addTearDown(client.close);
      final result = await exchangeMobileDesktopPairing(
        invite,
        endpoint,
        client: client,
      );
      expect(result.credential, 'fixture-credential');
      expect(result.hostInstanceId, _instance);
      expect(result.deviceKey, issuedDevice!['deviceKey']);
      expect(result.keyId, issuedDevice!['keyId']);
      expect(result.deviceKey, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(result.keyId, matches(RegExp(r'^[0-9a-f]{16}$')));
      expect(result.serverTime, 1780000000000);
    },
  );

  test(
    'rejects plaintext responses, redirects, and unselected endpoints',
    () async {
      final invite = MobileDesktopInvite.parse(_code())!;
      var requests = 0;
      for (final response in [
        http.Response('{"ok":true,"token":"plaintext"}', 200),
        http.Response('', 307, headers: {'location': 'http://other.example'}),
      ]) {
        final client = MockClient((_) async {
          requests++;
          return response;
        });
        addTearDown(client.close);
        await expectLater(
          exchangeMobileDesktopPairing(
            invite,
            invite.endpoints.single,
            client: client,
          ),
          throwsA(isA<MobileDesktopPairingException>()),
        );
      }
      final journal = MockClient((_) async {
        requests++;
        return http.Response('', 200);
      });
      addTearDown(journal.close);
      await expectLater(
        exchangeMobileDesktopPairing(
          invite,
          Uri.parse('http://192.168.50.9:1234'),
          client: journal,
        ),
        throwsA(isA<MobileDesktopPairingException>()),
      );
      expect(requests, 2);
    },
  );
}
