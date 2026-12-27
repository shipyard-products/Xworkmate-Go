import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xworkmate/mobile/mobile_host_probe.dart';

void main() {
  final endpoint = Uri.parse('https://test-host.example/remote/');

  test(
    'requires an authenticated DSH session list at the selected host',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/remote/api/mobile/v1/sessions');
        expect(request.headers['Authorization'], 'Bearer test-credential');
        expect(request.followRedirects, isFalse);
        return http.Response('{"ok":true,"items":[]}', 200);
      });
      await probeMobileHost(endpoint, 'test-credential', client: client);
    },
  );

  test('rejects an unrelated page, redirect, and refused credential', () async {
    for (final response in [
      http.Response('<html>Sign in</html>', 200),
      http.Response('', 302),
      http.Response('{"ok":false}', 403),
    ]) {
      final client = MockClient((_) async => response);
      await expectLater(
        probeMobileHost(endpoint, 'test-credential', client: client),
        throwsA(isA<MobileHostProbeException>()),
      );
    }
  });
}
