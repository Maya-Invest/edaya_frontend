import 'package:edaya_staff/core/browser_stub.dart' as browser;
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recorded/tape.dart';
import 'support.dart';

void main() {
  setUp(browser.clearStorage);

  testWidgets('leaving a lesson and choosing Discard clears the draft', (tester) async {
    final tape = Tape('a.kone');
    const address = '/classes/ci-6a/timetable?do=new';
    await openApp(tester, address, session: tape.session);
    await idle(tester);
    final start = find.byKey(const ValueKey('field-start'));
    expect(tester.widget<TimeField>(start).value, '08:00');
    tester.widget<TimeField>(start).onChanged('16:32');
    await settle(tester);
    await go(tester, '/dashboard');
    await tap(tester, find.text('Keep editing'));
    expect(tester.widget<TimeField>(start).value, '16:32');
    await go(tester, '/dashboard');
    await tap(tester, find.text('Discard'));
    await idle(tester);
    expect(at(tester), '/dashboard');
    await go(tester, address);
    expect(tester.widget<TimeField>(start).value, '08:00');
    expect(tape.sent, isEmpty);
  });
}
