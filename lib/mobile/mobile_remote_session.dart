import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'mobile_dsh_v2.dart';
import 'mobile_host_catalog.dart';
import 'mobile_session_models.dart';
import 'mobile_workflow_runs.dart';

class MobileRemoteSessionApi {
  MobileRemoteSessionApi(this.endpoint, this.token, {this.protocol}) {
    if (endpoint.scheme == 'http' && protocol != null) {
      _http.findProxy = (_) => 'DIRECT';
    }
  }

  final Uri endpoint;
  final String token;
  final MobileDshV2? protocol;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  void close() => _http.close(force: true);

  Future<(HttpClientResponse, MobileDshV2Request?)> _request(
    String path, {
    Map<String, String> query = const {},
    Map<String, Object?>? body,
    int? cursor,
  }) async {
    if (endpoint.scheme != 'https' &&
        (protocol == null || !isDesktopLanEndpoint(endpoint))) {
      throw const FormatException('该主机连接需要 HTTPS 或 DSH v2');
    }
    final apiPath = '/api/mobile/v1/$path';
    final parameters = {
      ...query,
      if (cursor != null && protocol != null) 'lastSeq': cursor.toString(),
    };
    final uri = Uri(
      scheme: endpoint.scheme,
      host: endpoint.host,
      port: endpoint.hasPort ? endpoint.port : null,
      path: '${endpoint.path.replaceFirst(RegExp(r'/+$'), '')}$apiPath',
      queryParameters: parameters.isEmpty ? null : parameters,
    );
    final method = body == null ? 'GET' : 'POST';
    final signed = await protocol?.prepare(
      method: method,
      path: apiPath,
      query: uri.hasQuery ? '?${uri.query}' : '',
      body: body,
    );
    final request = await _http.openUrl(method, uri);
    signed?.headers.forEach(request.headers.set);
    request.followRedirects = false;
    if (signed == null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    } else {
      request.headers.set('X-Dsh-Device-Credential', token);
    }
    if (cursor != null)
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
    if (cursor != null && signed == null) {
      request.headers.set('Last-Event-ID', '${query['sessionId']}:$cursor');
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      if (signed == null) {
        request.write(jsonEncode(body));
      } else {
        request.add(signed.bytes);
      }
    }
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      if (signed != null && response.statusCode == 400) {
        final text = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 5));
        if (text.length < 2048) {
          try {
            final result = jsonDecode(text);
            final error = result is Map ? result['error'] : null;
            if (error is Map && error['code'] == 'e2ee-clock-skew') {
              throw const HttpException('设备时间与桌面时间不同步，请校准后重试');
            }
          } on FormatException {
            // Some intermediaries return a non-JSON error document.
          }
        }
      } else {
        unawaited(response.drain<void>());
      }
      throw HttpException('主机请求失败 (${response.statusCode})');
    }
    return (response, signed);
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
    Map<String, Object?>? body,
  }) async {
    final (response, signed) = await _request(path, query: query, body: body);
    final wire =
        jsonDecode(
              await utf8.decoder
                  .bind(response)
                  .join()
                  .timeout(const Duration(seconds: 15)),
            )
            as Map<String, dynamic>;
    final value = signed == null
        ? wire
        : await protocol!.response(signed, wire);
    if (value['ok'] != true) throw const FormatException('主机未确认操作');
    return value;
  }

  Future<List<MobileSessionSummary>> sessions(String hostId) async {
    final result = await get('sessions');
    return (result['items'] as List)
        .whereType<Map<String, dynamic>>()
        .where((item) => item['id'] is String || item['sessionId'] is String)
        .map(
          (item) => MobileSessionSummary(
            id: (item['sessionId'] ?? item['id']) as String,
            hostId: hostId,
            title: item['title'] as String? ?? 'DSH 会话',
            workspace: item['cwd'] as String? ?? '',
            agentKind: 'DSH',
            status: item['running'] == true
                ? MobileSessionStatus.running
                : MobileSessionStatus.idle,
          ),
        )
        .toList();
  }

  Stream<Map<String, dynamic>> events(String sessionId, int cursor) async* {
    final (response, signed) = await _request(
      'session/stream',
      query: {'sessionId': sessionId},
      cursor: cursor,
    );
    if ((response.headers.value('x-dsh-proto') == '2') != (signed != null)) {
      final subscription = response.listen((_) {});
      await subscription.cancel();
      throw const _UnsupportedSessionStream();
    }
    final lines = response
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(const Duration(seconds: 45));
    final frame = <String>[];
    var frameNumber = 0;
    await for (final line in lines) {
      if (line.startsWith('data:')) {
        frame.add(line.substring(5).trimLeft());
      } else if (line.isEmpty && frame.isNotEmpty) {
        final data = jsonDecode(frame.join('\n'));
        frame.clear();
        if (data is! Map<String, dynamic>) {
          throw const FormatException('无效的会话流帧');
        }
        yield signed == null
            ? data
            : await protocol!.event(signed, data, ++frameNumber);
      }
    }
  }
}

class _UnsupportedSessionStream implements Exception {
  const _UnsupportedSessionStream();
}

class MobileRemoteSession extends StatefulWidget {
  const MobileRemoteSession({
    required this.api,
    required this.session,
    required this.onBack,
    super.key,
  });

  final MobileRemoteSessionApi api;
  final MobileSessionSummary session;
  final VoidCallback onBack;

  @override
  State<MobileRemoteSession> createState() => _MobileRemoteSessionState();
}

class _MobileRemoteSessionState extends State<MobileRemoteSession> {
  final _composer = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  StreamIterator<Map<String, dynamic>>? _events;
  Timer? _retryTimer;
  String _status = '正在连接';
  int _cursor = 0;
  bool _sending = false;
  (String, String)? _pendingMessage;
  bool _hasSnapshot = false;
  List<Map<String, dynamic>> _workflowRuns = const [];
  final _approvals = <String, Map<String, dynamic>>{};
  final _questions = <String, Map<String, dynamic>>{};
  final _drafts = <(Object?, Object?, Object?), String>{};

  String get _sessionId => widget.session.id;

  @override
  void initState() {
    super.initState();
    unawaited(_watch());
  }

  Future<void> _snapshot() async {
    final result = await widget.api.get(
      'session/messages',
      query: {'sessionId': _sessionId, 'limit': '50'},
    );
    if (!mounted) return;
    setState(() {
      _hasSnapshot = true;
      _drafts.clear();
      _cursor = (result['lastSeq'] as num?)?.toInt() ?? 0;
      _messages = (result['items'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();
    });
  }

  Future<void> _watch() async {
    while (mounted) {
      try {
        if (!_hasSnapshot) await _snapshot();
        if (!mounted) return;
        final events = StreamIterator(widget.api.events(_sessionId, _cursor));
        _events = events;
        setState(() {
          _approvals.clear();
          _questions.clear();
          _workflowRuns = const [];
          _drafts.clear();
        });
        while (await events.moveNext()) {
          if (!mounted) return;
          if (_status != '已连接') setState(() => _status = '已连接');
          final frame = events.current;
          if (frame['sessionId'] != null && frame['sessionId'] != _sessionId) {
            continue;
          }
          switch (frame['type']) {
            case 'session/workflow-runs':
              if (frame['runs'] case final List<Object?> runs) {
                setState(
                  () => _workflowRuns = runs
                      .whereType<Map<String, dynamic>>()
                      .where((run) => run['id'] is String)
                      .toList(),
                );
              }
            case 'session/resync-required':
              await _snapshot();
            case 'approval/requested':
              if (frame['approvalId'] case final String id) {
                setState(() => _approvals[id] = frame);
              }
            case 'approval/resolved':
              setState(() => _approvals.remove(frame['approvalId']));
            case 'question/requested':
              if (frame['rpcId'] case final String id) {
                setState(() => _questions[id] = frame);
              }
            case 'question/resolved':
              setState(() => _questions.remove(frame['questionRpcId']));
            case 'session/event':
              final event = frame['event'];
              if (event is! Map) continue;
              final data = event['data'];
              final chunk = data is Map ? data['chunk'] : null;
              if (data is Map &&
                  chunk is Map &&
                  chunk['type'] == 'text-delta' &&
                  chunk['text'] is String) {
                final key = (data['turn'], data['step'], chunk['index']);
                setState(
                  () => _drafts.update(
                    key,
                    (previous) => previous + (chunk['text'] as String),
                    ifAbsent: () => chunk['text'] as String,
                  ),
                );
              } else if (event['seq'] case final num seq when seq > _cursor) {
                await _snapshot();
              }
          }
        }
      } on _UnsupportedSessionStream {
        if (mounted) setState(() => _status = '主机会话流与设备凭据的协议不一致');
        return;
      } on HttpException catch (error) {
        if (mounted) setState(() => _status = error.message);
      } on Exception {
        if (mounted) setState(() => _status = '连接已中断，正在重试');
      } finally {
        await _events?.cancel();
        _events = null;
      }
      if (!mounted) return;
      _retryTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) unawaited(_watch());
      });
      return;
    }
  }

  Future<void> _act(String route, Map<String, Object?> input) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await widget.api.get(route, body: {'sessionId': _sessionId, ...input});
      if (route == 'session/send' && mounted) {
        _pendingMessage = null;
        _composer.clear();
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('主机已接收')));
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('主机未确认操作，请核对会话后再试')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _send() {
    final content = _composer.text.trim();
    if (content.isEmpty) return;
    final pending = _pendingMessage;
    final id = pending?.$1 == content
        ? pending!.$2
        : 'mobile-${DateTime.now().microsecondsSinceEpoch}';
    _pendingMessage = (content, id);
    unawaited(
      _act('session/send', {
        'content': content,
        'mode': 'steer',
        'clientMessageId': id,
      }),
    );
  }

  Future<void> _answer(Map<String, dynamic> frame) async {
    final questions = (frame['questions'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (questions.isEmpty) return;
    final values = <String, String>{};
    final answers = await showDialog<List<Map<String, Object?>>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('回答主机提问'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final question in questions)
                TextField(
                  decoration: InputDecoration(
                    labelText: question['question'] as String?,
                  ),
                  onChanged: (value) =>
                      values[question['id'] as String] = value.trim(),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              if (questions.any(
                (question) => (values[question['id']] ?? '').isEmpty,
              )) {
                return;
              }
              Navigator.pop(dialogContext, [
                for (final question in questions)
                  <String, Object?>{
                    'id': question['id'],
                    'selected': <String>[],
                    'custom': values[question['id']],
                  },
              ]);
            },
            child: const Text('提交'),
          ),
        ],
      ),
    );
    if (mounted && answers != null) {
      await _act('question/respond', {
        'rpcId': frame['rpcId'],
        'answer': {'answers': answers},
      });
    }
  }

  Widget _approvalCard(Map<String, dynamic> approval) => Card(
    child: ListTile(
      title: Text('审批 · ${approval['toolName'] ?? '主机工具'}'),
      subtitle: Text(
        [
          approval['fact'],
          approval['command'],
          approval['reason'],
        ].whereType<String>().join('\n'),
      ),
      trailing: Wrap(
        children: [
          for (final (label, outcome) in [
            ('拒绝', 'rejected'),
            ('仅本次批准', 'allowed-once'),
          ])
            TextButton(
              onPressed: _sending
                  ? null
                  : () => _act('approval/respond', {
                      'rpcId': approval['rpcId'],
                      'approvalId': approval['approvalId'],
                      'outcome': outcome,
                    }),
              child: Text(label),
            ),
        ],
      ),
    ),
  );

  String _body(Map<String, dynamic> message) {
    final content = message['content'];
    if (content is String) return content;
    if (content is List) {
      return content
          .whereType<Map<String, dynamic>>()
          .map((part) => part['text'])
          .whereType<String>()
          .join('\n');
    }
    return message['text'] as String? ?? '';
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    unawaited(_events?.cancel());
    _composer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: widget.onBack),
      title: Text(widget.session.title),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => _act('session/stop', const {}),
          child: const Text('停止'),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Text(_status),
          Expanded(
            child: ListView.builder(
              itemCount: _messages.length + (_drafts.isEmpty ? 0 : 1),
              itemBuilder: (_, index) {
                if (index == _messages.length) {
                  return ListTile(
                    title: const Text('DSH'),
                    subtitle: SelectableText(_drafts.values.join('\n')),
                  );
                }
                final message = _messages[index];
                if (message['workflow'] case final Map<String, dynamic> run
                    when message['kind'] == 'workflow') {
                  if (_workflowRuns.any((live) => live['id'] == run['id'])) {
                    return const SizedBox.shrink();
                  }
                  return MobileWorkflowRuns(runs: [run]);
                }
                return ListTile(
                  title: Text(message['role'] as String? ?? 'DSH'),
                  subtitle: SelectableText(_body(message)),
                );
              },
            ),
          ),
          if (_workflowRuns.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: SingleChildScrollView(
                child: MobileWorkflowRuns(runs: _workflowRuns),
              ),
            ),
          if (_approvals.isNotEmpty || _questions.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final approval in _approvals.values)
                    _approvalCard(approval),
                  for (final question in _questions.values)
                    ListTile(
                      title: const Text('主机等待回答'),
                      onTap: _sending ? null : () => _answer(question),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _composer,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: '补充指令',
                suffixIcon: IconButton(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                  tooltip: '发送',
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
