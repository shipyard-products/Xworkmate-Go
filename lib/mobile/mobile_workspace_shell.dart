import 'dart:async';

import 'package:flutter/material.dart';

import '../shell/dsh_runtime_supervisor.dart';
import '../shell/native_bridge.dart';
import '../shell/shell_webview_page.dart';
import 'mobile_host_catalog.dart';
import 'mobile_host_sheets.dart';
import 'mobile_account_button.dart';
import 'mobile_remote_session.dart';
import 'mobile_session_canvas.dart';
import 'mobile_session_models.dart';

/// Top-level Flutter Mobile shell fusing:
/// - Plan A: Xconnect-one multi-host catalog + on-demand full DSH WebView
/// - Orca-inspired Mobile UI: Host Hub, Needs You priority inbox, Session Canvas
class MobileWorkspaceShell extends StatefulWidget {
  const MobileWorkspaceShell({
    super.key,
    required this.supervisor,
    required this.nativeBridge,
    this.hostCatalog,
    this.webViewBuilder,
    this.initialNeedsYou = const <MobileNeedsYouItem>[],
    this.initialSessions = const <MobileSessionSummary>[],
  });

  final DshRuntimeSupervisor supervisor;
  final NativeBridgeDispatcher nativeBridge;
  final MobileHostCatalogController? hostCatalog;
  final ShellWebViewWidgetBuilder? webViewBuilder;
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
      unawaited(_connectHost(host));
    }
  }

  Future<void> _bootstrapCatalog() async {
    await _catalog.load();
    final active = _catalog.activeHost;
    if (active != null && mounted) {
      await _connectHost(active);
    }
  }

  Future<void> _connectHost(XConnectHostNode host) async {
    final generation = ++_hostGeneration;
    _remote?.close();
    setState(() {
      _remote = null;
      _remoteError = null;
      _openedSession = null;
      _showFullDshWebView = false;
      _sessions = widget.initialSessions
          .where((item) => item.hostId == host.id)
          .toList();
    });
    widget.supervisor.connectMobileEndpoint(host.endpointUri);
    final token = await _catalog.readHostToken(host.id);
    if (!mounted ||
        generation != _hostGeneration ||
        token == null ||
        token.isEmpty) {
      return;
    }
    final remote = MobileRemoteSessionApi(host.endpointUri, token);
    setState(() => _remote = remote);
    await _refreshSessions();
  }

  Future<void> _refreshSessions() async {
    final remote = _remote;
    final host = _catalog.activeHost;
    if (remote == null || host == null) return;
    try {
      final sessions = await remote.sessions(host.id);
      if (mounted && identical(remote, _remote)) {
        setState(() {
          _sessions = sessions;
          _remoteError = null;
        });
      }
    } on Exception {
      if (mounted && identical(remote, _remote)) {
        setState(() => _remoteError = '无法读取主机会话，请检查连接或设备授权');
      }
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
    );
    if (added != null && mounted) {
      await _connectHost(added);
    }
  }

  Future<void> _selectHost(XConnectHostNode node) async {
    await _catalog.selectHost(node.id);
    if (mounted) await _connectHost(node);
  }

  Future<void> _signOutAndDisconnect() async {
    ++_hostGeneration;
    _remote?.close();
    _remote = null;
    await _catalog.signOutAndDisconnect();
    widget.supervisor.disconnectMobile();
    if (mounted) {
      setState(() {
        _openedSession = null;
        _showFullDshWebView = false;
      });
    }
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
        final isConnected =
            runtimeState.phase == DshRuntimePhase.ready &&
            runtimeState.endpointUri != null;

        if (_showFullDshWebView && isConnected) {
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
          backgroundColor: Theme.of(context).colorScheme.surface,
          appBar: AppBar(
            backgroundColor: Theme.of(context).colorScheme.surface,
            scrolledUnderElevation: 0,
            titleSpacing: 16,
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
                        activeHost?.name ?? (isConnected ? '远程主机' : '未连接主机'),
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
              IconButton(
                key: const Key('mobile_add_host_toolbar'),
                tooltip: '添加主机',
                icon: const Icon(Icons.add),
                onPressed: _openAddHostDialog,
              ),
              if (isConnected)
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
    return SafeArea(
      key: const Key('shell_disconnected_view'),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: theme.colorScheme.primaryContainer,
                        foregroundColor: theme.colorScheme.onPrimaryContainer,
                        child: const Icon(Icons.devices_outlined),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      '连接工作区',
                      key: const Key('mobile_home_title'),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      runtimeState.errorMessage ??
                          '配对 Xconnect-one 主机，继续远程会话、处理审批或打开终端。',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const Key('mobile_add_host_button'),
                      onPressed: _openAddHostDialog,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('配对 Xconnect-one 节点'),
                    ),
                  ],
                ),
              ),
            ),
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
              Text(
                '工作区',
                key: const Key('mobile_home_title'),
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  runtimeState.endpointUri!.host,
                  if (activeHost != null) activeHost.permissionTier.label,
                  if (_themePreset != MobileThemePreset.auto)
                    _themePreset.label,
                ].join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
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
                      if (pendingNeedsYou.isNotEmpty)
                        Badge(label: Text('${pendingNeedsYou.length}')),
                      if (pendingNeedsYou.isEmpty)
                        Text('暂无', style: theme.textTheme.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (pendingNeedsYou.isNotEmpty)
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
                        child: Text('远程会话', style: theme.textTheme.titleLarge),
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
                      return _MobileSessionRow(
                        key: Key('mobile_session_card_${session.id}'),
                        session: session,
                        onTap: () => setState(() => _openedSession = session),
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
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            padding: const EdgeInsetsDirectional.only(start: 16, end: 5),
            decoration: ShapeDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              shape: StadiumBorder(
                side: BorderSide(color: theme.colorScheme.outlineVariant),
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
                      hintText: '发起任务或输入 / 指令',
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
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

class _MobileSessionRow extends StatelessWidget {
  const _MobileSessionRow({
    super.key,
    required this.session,
    required this.onTap,
  });

  final MobileSessionSummary session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, background, foreground) = switch (session.status) {
      MobileSessionStatus.running => (
        Icons.play_arrow_rounded,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      MobileSessionStatus.needsInput => (
        Icons.chat_bubble_outline_rounded,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      MobileSessionStatus.idle => (
        Icons.terminal_rounded,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      MobileSessionStatus.error => (
        Icons.error_outline_rounded,
        colors.errorContainer,
        colors.onErrorContainer,
      ),
    };

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: background,
        foregroundColor: foreground,
        child: Icon(icon, size: 21),
      ),
      title: Text(
        session.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (session.lastMessagePreview.trim().isNotEmpty)
            Text(
              session.lastMessagePreview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          Text(
            '${session.workspace} · ${session.agentKind} · ${session.status.label}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      isThreeLine: session.lastMessagePreview.trim().isNotEmpty,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (session.changedFilesCount > 0)
            Text(
              'Δ${session.changedFilesCount}',
              style: theme.textTheme.labelSmall,
            ),
          if (session.unreadCount > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: Badge(label: Text('${session.unreadCount}')),
            ),
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
      onTap: onTap,
    );
  }
}
