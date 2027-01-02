import 'package:edaya_staff/core/browser_stub.dart' as browser;
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recorded/tape.dart';
import 'support.dart';

void main() {
  setUp(browser.clearStorage);

  testWidgets('a lesson survives interruption until the editor is cancelled', (tester) async {
    final tape = Tape('a.kone');
    const address = '/classes/ci-6a/timetable?do=new';
    await openApp(tester, address, session: tape.session);
    await idle(tester);
    final start = find.byKey(const ValueKey('field-start'));
    final initial = tester.widget<TimeField>(start).value;
    tester.widget<TimeField>(start).onChanged('16:32');
    await settle(tester);
    await go(tester, '/dashboard');
    await tap(tester, find.text('Keep editing'));
    expect(tester.widget<TimeField>(start).value, '16:32');
    await openApp(tester, address, session: tape.session);
    await idle(tester);
    expect(tester.widget<TimeField>(start).value, '16:32');
    expect(find.text('Start over'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    await tap(tester, find.text('Discard'));
    await idle(tester);
    expect(at(tester), '/classes/ci-6a/timetable');
    await go(tester, address);
    expect(tester.widget<TimeField>(start).value, initial);
    expect(tape.sent, isEmpty);
  });
}
