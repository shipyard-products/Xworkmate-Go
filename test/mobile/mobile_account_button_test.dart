import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xworkmate/mobile/mobile_account_button.dart';

class _AccountClient extends MobileAccountClient {
  _AccountClient({this.restored});

  final String? restored;
  int signOutCount = 0;
  MobileAccountProvider? requestedProvider;
  bool cancelled = false;

  @override
  Future<String?> restore() async => restored;

  @override
  Future<String> signIn(
    MobileAccountProvider provider, {
    required Future<void> cancelled,
  }) async {
    requestedProvider = provider;
    await cancelled;
    this.cancelled = true;
    return Future<String>.error(StateError('cancelled'));
  }

  @override
  Future<void> signOut() async => signOutCount += 1;
}

void main() {
  test('only Accounts device-request URLs may receive the account bearer', () {
    final path = '/api/auth/device/request/${'a' * 64}';
    String? parse(String value) => MobileAccountClient.deviceRequestPath(value);
    expect(parse('https://accounts.svc.plus$path'), path);
    for (final invalid in [
      'http://accounts.svc.plus$path',
      'https://accounts.svc.plus.example.org$path',
      'https://other@accounts.svc.plus$path',
      'https://accounts.svc.plus:5443$path',
      'https://accounts.svc.plus$path?next=https://example.org',
      'https://accounts.svc.plus$path#confirmation',
      'https://accounts.svc.plus$path/decision',
    ]) {
      expect(parse(invalid), isNull, reason: invalid);
    }
  });

  test('accepts only the exact loopback callback and state', () {
    bool matches(
      String target, {
      String host = '127.0.0.1:49152',
      String method = 'GET',
    }) => MobileAccountClient.matchesCallback(
      method: method,
      host: host,
      uri: Uri.parse(target),
      port: 49152,
      state: 'expected',
    );

    const success = '/oauth/callback?state=expected&exchange_code=issued';
    expect(matches(success), isTrue);
    expect(matches('/oauth/callback?state=expected&error=cancelled'), isTrue);
    expect(matches('/oauth/callback?state=expected'), isFalse);
    expect(matches('/oauth/callback?state=expected&exchange_code='), isFalse);
    expect(matches('$success&exchange_code=other'), isFalse);
    expect(matches('$success&error=cancelled'), isFalse);
    expect(matches('$success&error='), isFalse);
    expect(matches('$success&state=expected'), isFalse);
    expect(matches(success.replaceFirst('expected', 'unrelated')), isFalse);
    expect(
      matches(success.replaceFirst('/oauth/callback', '/different')),
      isFalse,
    );
    expect(matches(success, host: 'localhost:49152'), isFalse);
    expect(matches(success, method: 'POST'), isFalse);
  });

  testWidgets('restores account and disconnects when signed out', (
    tester,
  ) async {
    final client = _AccountClient(restored: 'Account');
    var disconnected = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MobileAccountButton(
            client: client,
            onSignedOut: () => disconnected = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出账号'));
    await tester.pumpAndSettle();
    expect(client.signOutCount, 1);
    expect(disconnected, isTrue);
    expect(find.byTooltip('XWorkmate 账号登录'), findsOneWidget);
  });

  testWidgets('cancels an in-flight browser login', (tester) async {
    final client = _AccountClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileAccountButton(client: client)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('XWorkmate 账号登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用 Google 登录'));
    await tester.pumpAndSettle();
    expect(client.requestedProvider, MobileAccountProvider.google);
    await tester.tap(find.byTooltip('取消登录'));
    await tester.pumpAndSettle();
    expect(client.cancelled, isTrue);
    expect(find.byTooltip('XWorkmate 账号登录'), findsOneWidget);
  });
}
