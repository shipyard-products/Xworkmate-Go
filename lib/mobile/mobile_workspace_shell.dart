import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../shell/dsh_runtime_supervisor.dart';
import '../shell/native_bridge.dart';
import '../shell/shell_webview_page.dart';
import 'mobile_host_catalog.dart';
import 'mobile_host_sheets.dart';
import 'mobile_account_button.dart';
import 'mobile_desktop_pairing.dart';
import 'mobile_dsh_v2.dart';
import 'mobile_remote_session.dart';
import 'mobile_session_canvas.dart';
import 'mobile_session_models.dart';

/// Top-level Flutter Mobile shell fusing:
/// - Plan A: Xconnect-one multi-host catalog + on-demand full DSH WebView
/// - Orca-inspired Mobile UI: Host Hub, Needs You priority inbox, Session Canvas
class MobileWorkspaceShell extends StatefulWidget {
  static const recoveryKey = 'xworkmate.mobile.active_remote_session';
  const MobileWorkspaceShell({
    super.key,
    required this.supervisor,
    required this.nativeBridge,
    this.hostCatalog,
    this.webViewBuilder,
    this.sessionStore = const FlutterShellSecureStore(),
    this.remoteApi = MobileRemoteSessionApi.new,
    this.initialNeedsYou = const <MobileNeedsYouItem>[],
    this.initialSessions = const <MobileSessionSummary>[],
  });

  final DshRuntimeSupervisor supervisor;
  final NativeBridgeDispatcher nativeBridge;
  final MobileHostCatalogController? hostCatalog;
  final ShellWebViewWidgetBuilder? webViewBuilder;
  final ShellSecureStore sessionStore;
  final MobileRemoteSessionApi Function(Uri, String) remoteApi;
  final List<MobileNeedsYouItem> initialNeedsYou;
  final List<MobileSessionSummary> initialSessions;

  @override
  State<MobileWorkspaceShell> createState() => _MobileWorkspaceShellState();
}

class _MobileWorkspaceShellState extends State<MobileWorkspaceShell> {
  late final MobileHostCatalogController _catalog;
  late final bool _ownsCatalog;
  late List<MobileNeedsYouItem> _needsYou;
  late List<MobileSessionSummary> _sessions;
  final TextEditingController _homeComposerController = TextEditingController();
  MobileSessionSummary? _openedSession;
  MobileRemoteSessionApi? _remote;
  bool _lanReady = false;
  String? _remoteError;
  int _hostGeneration = 0;
  bool _creating = false;
  bool _showFullDshWebView = false;
  MobileThemePreset _themePreset = MobileThemePreset.auto;

  @override
  void initState() {
    super.initState();
    _ownsCatalog = widget.hostCatalog == null;
    _catalog = widget.hostCatalog ?? MobileHostCatalogController();
    _needsYou = List<MobileNeedsYouItem>.from(widget.initialNeedsYou);
    _sessions = List<MobileSessionSummary>.from(widget.initialSessions);
    if (!_catalog.isLoaded && _catalog.hosts.isEmpty) {
      unawaited(_bootstrapCatalog());
    } else if (_catalog.activeHost case final host?) {
      unawaited(_connectHost(host, restoreSession: true));
    }
  }

  Future<void> _bootstrapCatalog() async {
    await _catalog.load();
    final active = _catalog.activeHost;
    if (active != null && mounted) {
      await _connectHost(active, restoreSession: true);
    }
  }

  Future<void> _connectHost(
    XConnectHostNode host, {
    bool restoreSession = false,
  }) async {
    final generation = ++_hostGeneration;
    _remote?.close();
    setState(() {
      _remote = null;
      _lanReady = false;
      _remoteError = null;
      _openedSession = null;
      _showFullDshWebView = false;
      _sessions = widget.initialSessions
          .where((item) => item.hostId == host.id)
          .toList();
    });
    if (host.desktopInstanceId != null) {
      widget.supervisor.disconnectMobile();
      final credential = await _catalog.readDesktopLanCredential(host.id);
      if (!mounted || generation != _hostGeneration) return;
      if (credential == null) {
        setState(() => _remoteError = '桌面配对凭据缺失，请重新扫码。');
        return;
      }
      final remote = MobileRemoteSessionApi(
        host.endpointUri,
        credential.token,
        protocol: MobileDshV2(
          deviceKey: credential.deviceKey,
          keyId: credential.keyId,
        ),
      );
      setState(() => _remote = remote);
      await _refreshSessions(restoreSession: restoreSession);
      return;
    }
    widget.supervisor.connectMobileEndpoint(host.endpointUri);
    final token = await _catalog.readHostToken(host.id);
    if (!mounted ||
        generation != _hostGeneration ||
        token == null ||
        token.isEmpty) {
      return;
    }
    final remote = widget.remoteApi(host.endpointUri, token);
    setState(() => _remote = remote);
    await _refreshSessions(restoreSession: restoreSession);
  }

  Future<void> _refreshSessions({bool restoreSession = false}) async {
    final remote = _remote;
    final host = _catalog.activeHost;
    if (remote == null || host == null) return;
    try {
      final sessions = await remote.sessions(host.id);
      final recovered = restoreSession
          ? await _recoverSession(host.id, sessions)
          : null;
      if (mounted && identical(remote, _remote)) {
        setState(() {
          _sessions = sessions;
          _remoteError = null;
          _lanReady = host.desktopInstanceId != null;
          _openedSession ??= recovered;
        });
      }
    } on Exception {
      if (mounted && identical(remote, _remote)) {
        setState(() => _remoteError = '无法读取主机会话，请检查连接或设备授权');
      }
    }
  }

  Future<MobileSessionSummary?> _recoverSession(
    String hostId,
    List<MobileSessionSummary> sessions,
  ) async {
    try {
      final saved = await widget.sessionStore.read(
        MobileWorkspaceShell.recoveryKey,
      );
      if (saved == null) return null;
      final binding = jsonDecode(saved);
      if (binding is! Map || binding['hostId'] != hostId) return null;
      for (final session in sessions) {
        if (session.id == binding['sessionId']) return session;
      }
    } on Exception {
      debugPrint('Mobile remote session binding could not be read.');
    }
    return null;
  }

  Future<void> _rememberSession(MobileSessionSummary? session) async {
    try {
      if (session == null) {
        await widget.sessionStore.delete(MobileWorkspaceShell.recoveryKey);
      } else {
        await widget.sessionStore.write(
          MobileWorkspaceShell.recoveryKey,
          jsonEncode({'hostId': session.hostId, 'sessionId': session.id}),
        );
      }
    } on Exception {
      debugPrint('Mobile remote session binding could not be updated.');
    }
  }

  @override
  void dispose() {
    ++_hostGeneration;
    _remote?.close();
    _homeComposerController.dispose();
    if (_ownsCatalog) {
      _catalog.dispose();
    }
    super.dispose();
  }

  Future<void> _openAddHostDialog() async {
    final added = await showAddXConnectHostDialog(
      context: context,
      catalog: _catalog,
      onDesktopPaired: _saveDesktopPairing,
    );
    if (added != null && mounted) {
      await _connectHost(added);
    }
  }

  Future<XConnectHostNode> _saveDesktopPairing(
    MobileDesktopPairingResult result,
  ) async {
    final remote = MobileRemoteSessionApi(
      result.endpoint,
      result.credential,
      protocol: MobileDshV2(deviceKey: result.deviceKey, keyId: result.keyId),
    );
    try {
      await remote.sessions(result.hostInstanceId);
    } finally {
      remote.close();
    }
    return _catalog.addDesktopLanHost(
      name: result.name,
      endpoint: result.endpoint,
      instanceId: result.hostInstanceId,
      credential: (
        token: result.credential,
        deviceKey: result.deviceKey,
        keyId: result.keyId,
      ),
    );
  }

  Future<void> _selectHost(XConnectHostNode node) async {
    await _catalog.selectHost(node.id);
    if (mounted) await _connectHost(node);
  }

  Future<void> _signOutAndDisconnect() async {
    ++_hostGeneration;
    _remote?.close();
    _remote = null;
    _lanReady = false;
    widget.supervisor.disconnectMobile();
    final clearRecovery = _rememberSession(null);
    await _catalog.signOutAndDisconnect();
    if (mounted) {
      setState(() {
        _openedSession = null;
        _showFullDshWebView = false;
      });
    }
    await clearRecovery;
  }

  void _openHostCatalogSheet() {
    unawaited(
      showMobileHostCatalogSheet(
        context: context,
        catalog: _catalog,
        onSelectHost: _selectHost,
        onOpenAddHost: _openAddHostDialog,
        onOpenDiagnostics: () =>
            showMobileDiagnosticsSheet(context: context, catalog: _catalog),
        onSignOutDisconnect: _signOutAndDisconnect,
      ),
    );
  }

  void _resolveNeedsYou(String itemId) {
    setState(() {
      _needsYou = _needsYou
          .map(
            (item) => item.id == itemId ? item.copyWith(resolved: true) : item,
          )
          .toList(growable: false);
    });
    _catalog.recordDiagnostic(
      hostId: _catalog.activeHost?.id,
      level: MobileDiagnosticLevel.info,
      message: 'Operator resolved Needs You gate $itemId.',
    );
  }

  Future<void> _submitQuickPrompt() async {
    final prompt = _homeComposerController.text.trim();
    final host = _catalog.activeHost;
    final remote = _remote;
    if (_creating || prompt.isEmpty || host == null || remote == null) return;
    setState(() => _creating = true);
    try {
      final requestId = 'mobile-${DateTime.now().microsecondsSinceEpoch}';
      final result = await remote.get(
        'session/new',
        body: {'requestId': requestId},
      );
      if (!mounted || !identical(_remote, remote)) return;
      final sessionId = result['sessionId'] as String;
      setState(() {
        _openedSession = MobileSessionSummary(
          id: sessionId,
          hostId: host.id,
          title: 'DSH 会话',
          workspace: result['cwd'] as String? ?? host.name,
          agentKind: 'DSH',
          status: MobileSessionStatus.idle,
        );
        _homeComposerController.clear();
      });
      unawaited(_rememberSession(_openedSession!));
      await remote.get(
        'session/send',
        body: {
          'sessionId': sessionId,
          'content': prompt,
          'clientMessageId': requestId,
        },
      );
    } on Exception {
      if (mounted && identical(_remote, remote)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('主机未确认操作，请核对会话后再试')));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[widget.supervisor, _catalog]),
      builder: (context, _) {
        final runtimeState = widget.supervisor.state;
        final activeHost = _catalog.activeHost;
        final webEndpointReady =
            runtimeState.phase == DshRuntimePhase.ready &&
            runtimeState.endpointUri != null;
        final isConnected = webEndpointReady || _lanReady;

        if (_showFullDshWebView && webEndpointReady) {
          return Scaffold(
            key: const Key('mobile_workspace_shell'),
            appBar: AppBar(
              leading: IconButton(
                key: const Key('mobile_exit_dsh_webview'),
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _showFullDshWebView = false),
              ),
              title: Text(activeHost?.name ?? runtimeState.endpointUri!.host),
            ),
            body: ShellWebViewPage(
              supervisor: widget.supervisor,
              nativeBridge: widget.nativeBridge,
              webViewBuilder: widget.webViewBuilder,
            ),
          );
        }

        if (_openedSession != null && isConnected) {
          if (_remote case final remote?) {
            return MobileRemoteSession(
              key: ValueKey((_openedSession!.hostId, _openedSession!.id)),
              api: remote,
              session: _openedSession!,
              onBack: () {
                setState(() => _openedSession = null);
                unawaited(_rememberSession(null));
                unawaited(_refreshSessions());
              },
            );
          }
          return MobileSessionCanvas(
            session: _openedSession!,
            hostName: activeHost?.name ?? runtimeState.endpointUri!.host,
            onBack: () => setState(() => _openedSession = null),
          );
        }

        return Scaffold(
          key: const Key('mobile_workspace_shell'),
          appBar: AppBar(
            titleSpacing: 12,
            title: InkWell(
              key: const Key('mobile_host_switcher'),
              borderRadius: BorderRadius.circular(12),
              onTap: _openHostCatalogSheet,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isConnected
                            ? const Color(0xFF16A34A)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        activeHost?.name ??
                            (isConnected
                                ? runtimeState.endpointUri!.host
                                : '未连接 Xconnect-one 节点'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down, size: 18),
                  ],
                ),
              ),
            ),
            actions: <Widget>[
              MobileAccountButton(onSignedOut: _signOutAndDisconnect),
              if (webEndpointReady)
                IconButton(
                  key: const Key('mobile_open_dsh_webview'),
                  tooltip: '打开 DSH 完整面板',
                  icon: const Icon(Icons.open_in_browser),
                  onPressed: () => setState(() => _showFullDshWebView = true),
                ),
              PopupMenuButton<MobileThemePreset>(
                key: const Key('mobile_theme_preset_button'),
                tooltip: '移动端主题预设',
                icon: const Icon(Icons.palette_outlined),
                initialValue: _themePreset,
                onSelected: (preset) => setState(() => _themePreset = preset),
                itemBuilder: (_) => MobileThemePreset.values
                    .map(
                      (preset) => PopupMenuItem<MobileThemePreset>(
                        value: preset,
                        child: Text(preset.label),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ),
          body: isConnected
              ? _buildConnectedHome(context, activeHost, runtimeState)
              : _buildDisconnectedBody(context, runtimeState),
        );
      },
    );
  }

  Widget _buildDisconnectedBody(
    BuildContext context,
    DshRuntimeState runtimeState,
  ) {
    final theme = Theme.of(context);
    return Center(
      key: const Key('shell_disconnected_view'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.hub_outlined,
                size: 52,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                '连接桌面或远端工作区',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _remoteError ??
                    runtimeState.errorMessage ??
                    '在同一局域网扫描 DSH 桌面配对码，或添加 Xconnect-one HTTPS 主机。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('mobile_add_host_button'),
                onPressed: _openAddHostDialog,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('扫码或添加主机'),
              ),
              if (_remoteError != null &&
                  _catalog.activeHost?.desktopInstanceId != null)
                TextButton(
                  onPressed: () =>
                      unawaited(_connectHost(_catalog.activeHost!)),
                  child: const Text('重试连接桌面'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectedHome(
    BuildContext context,
    XConnectHostNode? activeHost,
    DshRuntimeState runtimeState,
  ) {
    final theme = Theme.of(context);
    final activeHostId = activeHost?.id;
    final pendingNeedsYou = _needsYou
        .where(
          (item) =>
              !item.resolved &&
              (activeHostId == null || item.hostId == activeHostId),
        )
        .toList(growable: false);
    final hostSessions = _sessions
        .where((s) => activeHostId == null || s.hostId == activeHostId)
        .toList(growable: false);

    return Column(
      key: const Key('mobile_orca_home'),
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  Chip(
                    avatar: const Icon(Icons.lock_outline, size: 16),
                    label: Text(
                      activeHost?.endpointUri.host ??
                          runtimeState.endpointUri!.host,
                    ),
                  ),
                  if (activeHost != null)
                    Chip(label: Text('权限: ${activeHost.permissionTier.label}')),
                  Chip(label: Text(_themePreset.label)),
                ],
              ),
              const SizedBox(height: 16),
              Column(
                key: const Key('mobile_needs_you_section'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        '待你处理 (Needs You)',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(width: 8),
                      Badge(label: Text('${pendingNeedsYou.length}')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (pendingNeedsYou.isEmpty)
                    Card(
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          '当前节点没有阻塞审批或 Agent 提问。',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    )
                  else
                    ...pendingNeedsYou.map((item) {
                      return Card(
                        key: Key('mobile_needs_you_card_${item.id}'),
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Text(
                                    '${item.severity} · ${item.kind.label}',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: theme.colorScheme.primary,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.title,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.summary,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: <Widget>[
                                  FilledButton(
                                    key: Key(
                                      'mobile_needs_you_approve_${item.id}',
                                    ),
                                    onPressed: () => _resolveNeedsYou(item.id),
                                    child: const Text('审批放行'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
              const SizedBox(height: 16),
              Column(
                key: const Key('mobile_sessions_section'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '活跃会话 & AgentTeams',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (_remote != null)
                        IconButton(
                          onPressed: _refreshSessions,
                          icon: const Icon(Icons.refresh),
                          tooltip: '刷新会话',
                        ),
                    ],
                  ),
                  if (_remoteError != null) Text(_remoteError!),
                  const SizedBox(height: 8),
                  if (hostSessions.isEmpty)
                    Card(
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          '暂无活跃会话，可在下方输入框直接发起任务或打开 DSH 完整面板。',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    )
                  else
                    ...hostSessions.map((session) {
                      return Card(
                        key: Key('mobile_session_card_${session.id}'),
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: ListTile(
                          title: Text(session.title),
                          subtitle: Text(
                            '${session.workspace} · ${session.agentKind} · ${session.status.label}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (session.changedFilesCount > 0)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(
                                    'Δ${session.changedFilesCount}',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () {
                            setState(() => _openedSession = session);
                            if (_remote != null) {
                              unawaited(_rememberSession(session));
                            }
                          },
                        ),
                      );
                    }),
                ],
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            key: const Key('mobile_composer_bar'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('mobile_composer_input'),
                    controller: _homeComposerController,
                    onSubmitted: (_) => _submitQuickPrompt(),
                    decoration: InputDecoration(
                      hintText: '向当前 Xconnect-one 节点发起任务或 / 指令...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('mobile_composer_send'),
                  icon: const Icon(Icons.arrow_upward),
                  onPressed: _creating || _remote == null
                      ? null
                      : _submitQuickPrompt,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
