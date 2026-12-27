import 'package:flutter/material.dart';

import 'mobile_desktop_pairing.dart';
import 'mobile_host_catalog.dart';
import 'mobile_host_probe.dart';
import 'mobile_host_qr_scanner.dart';

/// Shows the Orca-style Host Catalog bottom sheet for switching, adding, or
/// disconnecting Xconnect-one hosts.
Future<void> showMobileHostCatalogSheet({
  required BuildContext context,
  required MobileHostCatalogController catalog,
  required Future<void> Function(XConnectHostNode node) onSelectHost,
  required Future<void> Function() onOpenAddHost,
  required Future<void> Function() onOpenDiagnostics,
  required Future<void> Function() onSignOutDisconnect,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return ListenableBuilder(
        listenable: catalog,
        builder: (context, _) {
          final activeId = catalog.activeHost?.id;
          return Padding(
            key: const Key('mobile_host_catalog_sheet'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Xconnect-one 远端节点',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    IconButton(
                      key: const Key('mobile_diagnostics_button'),
                      tooltip: '连接诊断日志',
                      icon: const Icon(Icons.monitor_heart_outlined),
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await onOpenDiagnostics();
                      },
                    ),
                    FilledButton.tonalIcon(
                      key: const Key('mobile_sheet_add_host_button'),
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await onOpenAddHost();
                      },
                      icon: const Icon(Icons.qr_code_scanner, size: 18),
                      label: const Text('配对节点'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (catalog.hosts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('暂未配对 Xconnect-one 远端主机，请点击右上角「配对节点」。'),
                  )
                else
                  ...catalog.hosts.map((host) {
                    final selected = host.id == activeId;
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: ListTile(
                        key: Key('mobile_host_tile_${host.id}'),
                        leading: Icon(
                          selected ? Icons.dns : Icons.dns_outlined,
                          color: selected
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                        title: Text(host.name),
                        subtitle: Text(
                          '${host.endpointUri.host} · 权限: ${host.permissionTier.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: selected
                            ? Icon(
                                Icons.check_circle,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          await onSelectHost(host);
                        },
                      ),
                    );
                  }),
                const Divider(height: 24),
                OutlinedButton.icon(
                  key: const Key('mobile_sign_out_disconnect'),
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await onSignOutDisconnect();
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('登出并断开所有远端会话'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Dialog for pairing or manually adding a strict `https://` Xconnect-one host.
Future<XConnectHostNode?> showAddXConnectHostDialog({
  required BuildContext context,
  required MobileHostCatalogController catalog,
  MobileHostProbe probe = probeMobileHost,
  Future<String?> Function(BuildContext) scan = scanMobileQrCode,
  MobileDesktopPairExchange exchange = exchangeMobileDesktopPairing,
  Future<XConnectHostNode> Function(MobileDesktopPairingResult)?
  onDesktopPaired,
}) {
  return showDialog<XConnectHostNode>(
    context: context,
    builder: (dialogContext) => _AddXConnectHostDialog(
      catalog: catalog,
      probe: probe,
      scan: scan,
      exchange: exchange,
      onDesktopPaired: onDesktopPaired,
    ),
  );
}

class _AddXConnectHostDialog extends StatefulWidget {
  const _AddXConnectHostDialog({
    required this.catalog,
    required this.probe,
    required this.scan,
    required this.exchange,
    required this.onDesktopPaired,
  });

  final MobileHostCatalogController catalog;
  final MobileHostProbe probe;
  final Future<String?> Function(BuildContext) scan;
  final MobileDesktopPairExchange exchange;
  final Future<XConnectHostNode> Function(MobileDesktopPairingResult)?
  onDesktopPaired;

  @override
  State<_AddXConnectHostDialog> createState() => _AddXConnectHostDialogState();
}

class _AddXConnectHostDialogState extends State<_AddXConnectHostDialog> {
  final TextEditingController _pairingController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _endpointController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();
  MobilePermissionTier _tier = MobilePermissionTier.approve;
  String? _scannedNodeId;
  String? _errorText;
  bool _submitting = false;

  @override
  void dispose() {
    _pairingController.dispose();
    _nameController.dispose();
    _endpointController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _applyPairingPayload() =>
      _applyHostMetadata(_pairingController.text);

  Future<void> _scanHostCode() async {
    final value = await widget.scan(context);
    if (mounted && value != null) {
      await _applyHostMetadata(value, fromCamera: true);
    }
  }

  Future<void> _applyHostMetadata(
    String input, {
    bool fromCamera = false,
  }) async {
    final source = Uri.tryParse(input.trim());
    if (source?.scheme == 'xconnect' && source?.host == 'join') {
      setState(() {
        _pairingController.clear();
        _errorText =
            '这是 Xconnect-one 设备入网邀请。请在支持入网的 Xconnect-one 客户端兑换，然后回到这里填写 DSH 主机 HTTPS 地址和单独签发的设备凭据。';
      });
      return;
    }
    if (source?.scheme == 'dshpair') {
      final invite = MobileDesktopInvite.parse(input);
      setState(() {
        _pairingController.clear();
        _errorText = null;
      });
      if (widget.onDesktopPaired == null) {
        setState(() => _errorText = '这是 DSH 桌面面板的配对票据。此环境需要主机签发的设备凭据。');
      } else if (invite == null) {
        setState(() => _errorText = '配对码无效或版本过旧。请打开桌面 DSH 移动连接面板，扫描当前二维码。');
      } else if (invite.endpoints.isEmpty) {
        setState(
          () => _errorText = '配对码没有受支持的私有局域网地址。请打开桌面 DSH 的局域网连接，再刷新二维码。',
        );
      } else {
        await _confirmDesktopPairing(invite);
      }
      return;
    }
    final parsed = fromCamera && source?.scheme != 'xworkmate'
        ? null
        : parseXConnectPairingUri(input);
    if (parsed == null) {
      setState(() {
        _errorText = '请使用有效的 XWorkmate 主机配置码和 HTTPS 地址。';
      });
      return;
    }
    setState(() {
      _pairingController.clear();
      _nameController.text = parsed.name;
      _endpointController.text = parsed.endpointUri.toString();
      _tokenController.clear();
      _scannedNodeId = parsed.xconnectNodeId;
      _errorText = null;
    });
  }

  Future<void> _confirmDesktopPairing(MobileDesktopInvite invite) async {
    final endpoint = await showDialog<Uri>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('确认配对 DSH 桌面主机'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Text('${invite.name}\n当前桌面配对流程会向此设备授予完整主机权限。请核对来源并选择连接地址。'),
          ),
          for (final endpoint in invite.endpoints)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(endpoint),
              child: Text('配对 ${endpoint.origin}'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (!mounted || endpoint == null) return;
    setState(() => _submitting = true);
    try {
      final paired = await widget.exchange(invite, endpoint);
      final node = await widget.onDesktopPaired!(paired);
      if (mounted) Navigator.of(context).pop(node);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = error is MobileDesktopPairingException
            ? error.message
            : '设备凭据未能保存。请在桌面设备列表中检查授权并重新扫码。';
      });
    }
  }

  Future<void> _submit() async {
    final uri = Uri.tryParse(_endpointController.text.trim());
    final validation = validateMobileHostEndpoint(uri);
    if (!validation.isValid || uri == null) {
      setState(() {
        _errorText = validation.errorMessage;
      });
      return;
    }
    final credential = _tokenController.text.trim();
    if (credential.isEmpty) {
      setState(() => _errorText = '请输入主机为此设备签发的 DSH 凭据。');
      return;
    }
    final name = _nameController.text;
    final tier = _tier;
    final nodeId = _scannedNodeId;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await widget.probe(uri, credential);
      if (!mounted) return;
      final node = await widget.catalog.addHost(
        name: name,
        endpointUri: uri,
        xconnectNodeId: nodeId,
        permissionTier: tier,
        authToken: credential,
      );
      if (mounted) {
        Navigator.of(context).pop(node);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = error is MobileHostProbeException
              ? error.message
              : '连接或保存主机失败，请检查地址与权限配置。';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('mobile_add_host_dialog'),
      title: const Text('添加 Xconnect-one 远端主机'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            OutlinedButton.icon(
              key: const Key('mobile_scan_host_code'),
              onPressed: _submitting ? null : _scanHostCode,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('扫描主机配置码'),
            ),
            const Text('支持 DSH 桌面局域网配对码。主机配置码可填入手动连接地址。'),
            TextField(
              key: const Key('mobile_pairing_payload_input'),
              controller: _pairingController,
              enabled: !_submitting,
              obscureText: true,
              decoration: InputDecoration(
                labelText: '粘贴主机配置 URI / JSON（可选）',
                hintText: 'xworkmate://pair?endpoint=https://...',
                suffixIcon: IconButton(
                  key: const Key('mobile_parse_pairing_button'),
                  tooltip: '解析配对信息',
                  icon: const Icon(Icons.auto_fix_high),
                  onPressed: _submitting ? null : _applyPairingPayload,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('mobile_host_name_input'),
              controller: _nameController,
              enabled: !_submitting,
              decoration: const InputDecoration(
                labelText: '节点名称',
                hintText: '例如：Mac Studio · 办公室',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('mobile_host_endpoint_input'),
              controller: _endpointController,
              keyboardType: TextInputType.url,
              enabled: !_submitting,
              onChanged: (_) {
                _tokenController.clear();
                _scannedNodeId = null;
              },
              decoration: const InputDecoration(
                labelText: 'Xconnect-one HTTPS 地址',
                hintText: 'https://mac-studio.xconnect.internal',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('mobile_host_token_input'),
              controller: _tokenController,
              enabled: !_submitting,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'DSH 设备凭据（仅存于安全存储）'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<MobilePermissionTier>(
              key: const Key('mobile_permission_tier_select'),
              initialValue: _tier,
              decoration: const InputDecoration(labelText: '主机已授予的权限档位'),
              items: MobilePermissionTier.values
                  .map(
                    (tier) => DropdownMenuItem<MobilePermissionTier>(
                      value: tier,
                      child: Text('${tier.label} (${tier.wireName})'),
                    ),
                  )
                  .toList(growable: false),
              onChanged: _submitting
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _tier = value);
                      }
                    },
            ),
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                key: const Key('mobile_add_host_error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('mobile_confirm_add_host_button'),
          onPressed: _submitting ? null : _submit,
          child: const Text('保存并连接'),
        ),
      ],
    );
  }
}

/// Shows token-scrubbed Xconnect-one connection diagnostics logs.
Future<void> showMobileDiagnosticsSheet({
  required BuildContext context,
  required MobileHostCatalogController catalog,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) {
      return Padding(
        key: const Key('mobile_diagnostics_sheet'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Xconnect-one 连接诊断日志',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (catalog.diagnostics.isEmpty)
              const Text('暂无连接日志。')
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: catalog.diagnostics.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final entry = catalog.diagnostics[index];
                    return ListTile(
                      dense: true,
                      leading: Icon(switch (entry.level) {
                        MobileDiagnosticLevel.info => Icons.info_outline,
                        MobileDiagnosticLevel.warning =>
                          Icons.warning_amber_outlined,
                        MobileDiagnosticLevel.error => Icons.error_outline,
                      }, size: 18),
                      title: Text(entry.message),
                      subtitle: Text(entry.timestamp.toIso8601String()),
                    );
                  },
                ),
              ),
          ],
        ),
      );
    },
  );
}
