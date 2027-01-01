import 'package:clock/clock.dart';
import 'package:edaya_admin/demo/demo_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  testWidgets('expiry removes the open result and actions without touching case history', (
    tester,
  ) async {
    final api = DemoApi(latency: Duration.zero);
    final deadline = clock.fromNowBy(const Duration(minutes: 1));
    api.grants.first['expiresAt'] = deadline.toUtc().toIso8601String();
    await openApp(tester, '/support?id=case-0', api: api);
    await tap(tester, find.widgetWithText(OutlinedButton, 'School summary'));
    expect(find.text('Location'), findsOneWidget);
    final history = find.textContaining('Nous avons retrouvé les envois');
    expect(history, findsOneWidget);
    final count = api.activity.length;
    await tester.pump(deadline.difference(clock.now()));
    await tester.pump();
    expect(find.text('Location'), findsNothing);
    expect(find.text('School summary'), findsNothing);
    expect(find.text('Request access'), findsOneWidget);
    expect(history, findsOneWidget);
    expect(api.activity, hasLength(count));
  });

  testWidgets('temporary access clears the structure at expiry', (tester) async {
    final api = DemoApi(latency: Duration.zero);
    final deadline = clock.fromNowBy(const Duration(minutes: 1));
    api.grants.first['expiresAt'] = deadline.toUtc().toIso8601String();
    await openApp(tester, '/support/access?id=grant-0', api: api);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Structure counts'));
    expect(find.text('Grade levels'), findsOneWidget);
    final count = api.activity.length;
    await tester.pump(deadline.difference(clock.now()));
    await tester.pump();
    expect(find.text('Grade levels'), findsNothing);
    expect(find.text('Read school data'), findsNothing);
    expect(find.text('End this access'), findsNothing);
    expect(find.text('Expired'), findsWidgets);
    expect(api.activity, hasLength(count));
  });

  testWidgets('a late read cannot appear under the next grant for the same case', (tester) async {
    final api = DemoApi(latency: const Duration(milliseconds: 200));
    final deadline = clock.fromNowBy(const Duration(minutes: 1));
    api.grants.insert(0, {
      ...api.grants.first,
      'id': 'summary-only',
      'actions': ['school.summary'],
      'expiresAt': deadline.toUtc().toIso8601String(),
    });
    api.grants[1]['actions'] = ['school.onboarding'];
    await openApp(tester, '/support?id=case-0', api: api);
    await settle(tester);
    expect(find.text('School summary'), findsOneWidget);
    await tester.pump(deadline.difference(clock.now()) - const Duration(milliseconds: 100));
    await tap(tester, find.widgetWithText(OutlinedButton, 'School summary'));
    expect(api.calls.where((path) => path.endsWith('/support/read')), hasLength(1));
    expect(find.text('Setup progress'), findsOneWidget);
    expect(find.text('Location'), findsNothing);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Setup progress'));
    expect(find.text('Setup complete'), findsOneWidget);
    await tester.pump(const Duration(minutes: 42));
    await tester.pump();
    expect(find.text('Setup complete'), findsNothing);
    expect(find.text('Request access'), findsOneWidget);
  });
}
