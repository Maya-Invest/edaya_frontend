import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

/// Seed synthetic snapshots without exposing setters in the application API.
/// Levit asReadable is a statically narrowed view of the source.
extension FixtureValue<T> on LxReadable<T> {
  set fixture(T snapshot) => (this as LxVar<T>).value = snapshot;
}

/// Pump both event queues for subscriptions created inside testWidgets.
Future<void> closeEditorTestScope(
  WidgetTester tester,
  LevitTestScope scope,
) async {
  var done = false;
  final closing = scope.close().whenComplete(() => done = true);
  for (var i = 0; !done && i < 1000; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  if (!done) throw StateError('Editor scope did not finish cleanup');
  await closing;
}
