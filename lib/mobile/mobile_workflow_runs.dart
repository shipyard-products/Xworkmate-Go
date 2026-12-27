import 'package:flutter/material.dart';

/// Renders the workflow projection emitted by the DSH host.
class MobileWorkflowRuns extends StatelessWidget {
  const MobileWorkflowRuns({required this.runs, super.key});

  final List<Map<String, dynamic>> runs;

  static Iterable<Map<String, dynamic>> _rows(Object? value) =>
      value is List ? value.whereType<Map<String, dynamic>>() : const [];

  static String _label(Object? value, String fallback) =>
      value is String && value.trim().isNotEmpty ? value : fallback;

  static String _status(Object? value) => switch (value) {
    'running' => '运行中',
    'completed' => '已完成',
    'failed' => '失败',
    'cancelled' => '已取消',
    'interrupted' => '已中断',
    _ => '状态未知',
  };

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final run in runs)
        Card(
          child: ExpansionTile(
            title: Text(_label(run['name'], 'Agent 工作流')),
            subtitle: Text(_status(run['status'])),
            children: [
              for (final phase in _rows(run['phases'])) ...[
                if (phase['phase'] case final String name when name.isNotEmpty)
                  ListTile(title: Text(name), dense: true),
                for (final member in _rows(phase['members']))
                  ListTile(
                    title: Text(_label(member['label'], 'Agent')),
                    subtitle: Text(_status(member['status'])),
                    dense: true,
                  ),
              ],
            ],
          ),
        ),
    ],
  );
}
