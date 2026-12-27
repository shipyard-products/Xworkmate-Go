import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../shell/native_bridge.dart';

const _sessionKey = 'xworkmate.mobile.accounts.session';
const _timeout = Duration(seconds: 15);
final _accounts = Uri.https('accounts.svc.plus');

enum MobileAccountProvider {
  google('Google'),
  github('GitHub'),
  apple('Apple');

  const MobileAccountProvider(this.label);
  final String label;
}

class _OAuthFailure implements Exception {
  const _OAuthFailure(this.message);
  final String message;
}

String _randomHex() {
  final random = Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class MobileAccountClient {
  const MobileAccountClient({
    ShellSecureStore store = const FlutterShellSecureStore(),
  }) : _store = store;

  final ShellSecureStore _store;

  Future<Map<String, Object?>> _request(
    String method,
    String path, {
    String? token,
    String? verifier,
    Map<String, String>? payload,
  }) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.openUrl(method, _accounts.resolve(path));
      request.followRedirects = false;
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (verifier != null) {
        request.headers.set('X-OAuth-Browser-Key', verifier);
      }
      if (payload != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(payload));
      }
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == HttpStatus.unauthorized) {
        throw const _OAuthFailure('登录已失效，请重新登录。');
      }
      if (response.statusCode == HttpStatus.noContent) return const {};
      if (response.statusCode != HttpStatus.ok) {
        throw const _OAuthFailure('Accounts 暂时无法完成登录，请稍后再试。');
      }
      final body = await utf8.decoder.bind(response).join().timeout(_timeout);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) {
        throw const _OAuthFailure('Accounts 返回了无法识别的会话。');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> accessToken() => _store.read(_sessionKey);

  String _accountLabel(Map<String, Object?> payload) {
    final user = payload['user'];
    if (user is! Map<String, Object?>) {
      throw const _OAuthFailure('Accounts 返回了无法识别的账号。');
    }
    for (final key in ['email', 'username', 'name']) {
      final value = user[key];
      if (value is String && value.trim().isNotEmpty) return value;
    }
    return 'XWorkmate 账号';
  }

  Future<String?> restore() async {
    final token = await accessToken();
    if (token == null) return null;
    try {
      return _accountLabel(
        await _request('GET', '/api/auth/session', token: token),
      );
    } on _OAuthFailure catch (failure) {
      if (failure.message == '登录已失效，请重新登录。') {
        await _store.delete(_sessionKey);
      }
      rethrow;
    }
  }

  @visibleForTesting
  static bool matchesCallback({
    required String method,
    required String? host,
    required Uri uri,
    required int port,
    required String state,
  }) {
    final parameters = uri.queryParametersAll;
    final codes = parameters['exchange_code'];
    final errors = parameters['error'];
    final hasCode = codes?.length == 1 && codes!.single.isNotEmpty;
    final hasError = errors?.length == 1 && errors!.single.isNotEmpty;
    final hasOneOutcome =
        (hasCode && errors == null) || (hasError && codes == null);
    return method == 'GET' &&
        host == '127.0.0.1:$port' &&
        uri.path == '/oauth/callback' &&
        parameters['state']?.length == 1 &&
        parameters['state']?.single == state &&
        hasOneOutcome;
  }

  Future<String> signIn(
    MobileAccountProvider provider, {
    required Future<void> cancelled,
  }) async {
    final state = _randomHex();
    final verifier = _randomHex();
    final challenge = base64UrlEncode(
      sha256.convert(utf8.encode(verifier)).bytes,
    ).replaceAll('=', '');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final result = Completer<Uri?>();
    final subscription = server.listen((request) async {
      final callback = request.uri;
      final valid = matchesCallback(
        method: request.method,
        host: request.headers.value(HttpHeaders.hostHeader),
        uri: callback,
        port: server.port,
        state: state,
      );
      request.response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      request.response.headers.set('Referrer-Policy', 'no-referrer');
      request.response.headers.contentType = ContentType.text;
      request.response.statusCode = valid
          ? HttpStatus.ok
          : HttpStatus.badRequest;
      request.response.write(valid ? '请返回 XWorkmate 查看登录结果。' : '登录请求无效。');
      try {
        await request.response.close();
      } on IOException {
        // The browser can close the page after sending the callback.
      }
      if (valid && !result.isCompleted) result.complete(callback);
    });
    unawaited(
      cancelled.then((_) {
        if (!result.isCompleted) result.complete(null);
      }),
    );

    Uri? callback;
    try {
      final authorization = _accounts
          .resolve('/api/auth/oauth/mobile/${provider.name}')
          .replace(
            queryParameters: {
              'state': state,
              'code_challenge': challenge,
              'code_challenge_method': 'S256',
              'redirect_port': server.port.toString(),
            },
          );
      if (!await launchUrl(
        authorization,
        mode: LaunchMode.externalApplication,
      )) {
        throw const _OAuthFailure('无法打开系统浏览器。');
      }
      callback = await result.future.timeout(
        const Duration(minutes: 3),
        onTimeout: () => null,
      );
    } finally {
      await subscription.cancel();
      await server.close(force: true);
    }

    final codes = callback?.queryParametersAll['exchange_code'];
    if (codes == null || codes.length != 1 || codes.single.isEmpty) {
      throw const _OAuthFailure('登录已取消、已过期或需要在 Accounts 完成验证。');
    }
    final data = await _request(
      'POST',
      '/api/auth/token/exchange',
      verifier: verifier,
      payload: {'exchange_code': codes.single},
    );
    if (data['requiresEmailBinding'] == true) {
      throw const _OAuthFailure('请先在 Accounts 完成邮箱验证，再返回 XWorkmate 登录。');
    }
    final name = _accountLabel(data);
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const _OAuthFailure('Accounts 返回了无法识别的会话。');
    }
    await _store.write(_sessionKey, token);
    return name;
  }

  Future<void> signOut() async {
    final token = await accessToken();
    if (token == null) return;
    await _store.delete(_sessionKey);
    await _request('DELETE', '/api/auth/session', token: token);
  }
}

enum _AccountMenuAction { signOut }

class MobileAccountButton extends StatefulWidget {
  const MobileAccountButton({
    super.key,
    this.client = const MobileAccountClient(),
    this.onSignedOut,
  });

  final MobileAccountClient client;
  final VoidCallback? onSignedOut;

  @override
  State<MobileAccountButton> createState() => _MobileAccountButtonState();
}

class _MobileAccountButtonState extends State<MobileAccountButton> {
  Completer<void>? _cancel;
  String? _name;
  bool _working = true;

  @override
  void initState() {
    super.initState();
    unawaited(_run(() async => _name = await widget.client.restore()));
  }

  @override
  void dispose() {
    _cancelLogin();
    super.dispose();
  }

  void _cancelLogin() {
    final pending = _cancel;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _working = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      final message = error is _OAuthFailure
          ? error.message
          : '无法连接 Accounts，请稍后再试。';
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_working) {
      return IconButton(
        tooltip: _cancel == null ? '验证账号' : '取消登录',
        onPressed: _cancel == null ? null : _cancelLogin,
        icon: Icon(_cancel == null ? Icons.hourglass_empty : Icons.close),
      );
    }
    return PopupMenuButton<Object>(
      tooltip: _name ?? 'XWorkmate 账号登录',
      icon: Icon(_name == null ? Icons.person_outline : Icons.person),
      itemBuilder: (_) => [
        if (_name case final name?) ...[
          PopupMenuItem(enabled: false, child: Text(name)),
          const PopupMenuItem(
            value: _AccountMenuAction.signOut,
            child: Text('退出账号'),
          ),
        ] else
          for (final provider in MobileAccountProvider.values)
            PopupMenuItem(
              value: provider,
              child: Text('使用 ${provider.label} 登录'),
            ),
      ],
      onSelected: (provider) {
        if (provider == _AccountMenuAction.signOut) {
          unawaited(
            _run(() async {
              _name = null;
              widget.onSignedOut?.call();
              await widget.client.signOut();
            }),
          );
          return;
        }
        final cancellation = Completer<void>();
        _cancel = cancellation;
        unawaited(
          _run(() async {
            try {
              _name = await widget.client.signIn(
                provider as MobileAccountProvider,
                cancelled: cancellation.future,
              );
            } finally {
              _cancel = null;
            }
          }),
        );
      },
    );
  }
}
