import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';

final _open = <LScopeController>[];

/// For the `lifecycle` of a scope that a widget test mounts itself. The test
/// then ends only once everything the scope owned has finished, and fails when
/// that cleanup fails.
LScopeController closedWithTest(WidgetTester tester) {
  final lifecycle = LScopeController();
  _open.add(lifecycle);
  addTearDown(() => closeTestScopes(tester));
  return lifecycle;
}

/// Leaves the app now, as a restart does, and waits for its cleanup.
Future<void> closeTestScopes(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  while (_open.isNotEmpty) {
    await closeScopeLifecycleInTest(
      _open.removeLast(),
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}
