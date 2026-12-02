// Found by running the published package from an empty folder:
// - `delay` passed validation and then had no executor branch;
// - stopping the runtime while a loop process waited threw out of the loop
//   ("Scheduler not running") and took the program down;
// - a load that failed validation said only how many errors there were.
import 'dart:async';

import 'package:mcp_flow_runtime/mcp_flow_runtime.dart';
import 'package:test/test.dart';

Map<String, dynamic> _loop(String waitAction) => {
      'version': '1.0.0',
      'state': {
        'n': {'type': 'number', 'initial': 0},
      },
      'processes': [
        {
          'id': 'counter',
          'trigger': {'type': 'startup'},
          'loop': true,
          'steps': [
            {'action': 'increment', 'params': {'key': 'n'}},
            {'action': waitAction, 'params': {'ms': 200}},
          ],
        },
      ],
    };

void main() {
  test('delay runs as wait', () async {
    final runtime = McpFlowRuntime();
    await runtime.loadFlow(_loop('delay'));
    await runtime.start();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final n = runtime.getState('n') as num;
    await runtime.stop();
    expect(n, greaterThanOrEqualTo(2),
        reason: 'a validated `delay` step must execute, not fail the loop');
  });

  test('stopping while a loop waits does not throw out of the loop', () async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final runtime = McpFlowRuntime();
      await runtime.loadFlow(_loop('wait'));
      await runtime.start();
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      await runtime.stop();
      // Let the iteration that was waiting finish after the stop.
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }, (e, _) => errors.add(e));
    expect(errors, isEmpty);
  });

  test('a failed validation names the first error', () async {
    final runtime = McpFlowRuntime();
    final flow = _loop('notAnAction');
    try {
      await runtime.loadFlow(flow);
      fail('validation should reject an unknown action');
    } on FlowValidationError catch (e) {
      expect(e.message, contains('notAnAction'));
      expect(RegExp(r'error\(s\)').allMatches(e.toString()).length, 1,
          reason: 'the count is written once');
    }
  });
}
