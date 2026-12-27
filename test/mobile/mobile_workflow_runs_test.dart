import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xworkmate/mobile/mobile_workflow_runs.dart';

void main() {
  testWidgets('shows independent host-reported workflow member states', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MobileWorkflowRuns(
            runs: [
              {
                'name': '发布验证',
                'status': 'running',
                'phases': [
                  {
                    'phase': '检查',
                    'members': [
                      {'label': 'Android', 'status': 'completed'},
                      {'label': 'iOS', 'status': 'failed'},
                    ],
                  },
                ],
              },
            ],
          ),
        ),
      ),
    );
    expect(find.text('运行中'), findsOneWidget);
    await tester.tap(find.text('发布验证'));
    await tester.pumpAndSettle();
    expect(find.text('Android'), findsOneWidget);
    expect(find.text('iOS'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('失败'), findsOneWidget);
  });
}
