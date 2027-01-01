import 'package:clock/clock.dart';
import 'package:edaya_admin/demo/demo_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

(DemoApi, DateTime) oneMinuteGrant() {
  final api = DemoApi(latency: Duration.zero);
  final deadline = clock.fromNowBy(const Duration(minutes: 1));
  api.grants.first['expiresAt'] = deadline.toUtc().toIso8601String();
  return (api, deadline);
}

void main() {
  testWidgets('expiry removes the open result and actions without touching case history', (
    tester,
  ) async {
    final (api, deadline) = oneMinuteGrant();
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
    final (api, deadline) = oneMinuteGrant();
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

  testWidgets('returning from a hidden tab enforces elapsed wall time before the timer runs', (
    tester,
  ) async {
    var time = clock.now();
    await withClock(Clock(() => time), () async {
      final (api, _) = oneMinuteGrant();
      await openApp(tester, '/support?id=case-0', api: api);
      await tap(tester, find.widgetWithText(OutlinedButton, 'Setup progress'));
      expect(find.text('Setup complete'), findsOneWidget);
      final reads = api.calls.where((path) => path.endsWith('/support/read'));
      expect(reads, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      // Wall time advances while the tab's event loop stays suspended.
      time = time.add(const Duration(minutes: 2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Setup complete'), findsNothing);
      expect(find.text('Request access'), findsOneWidget);
      expect(reads, hasLength(1));
    });
  });

  testWidgets('a pending request expires without exposing a different operator’s approval', (
    tester,
  ) async {
    final api = DemoApi(latency: Duration.zero);
    final deadline = clock.fromNowBy(const Duration(minutes: 1));
    api.grants.insert(0, {
      ...api.grants.first,
      'id': 'another-approval',
      'operatorId': 'operator-claire',
    });
    api.grants[1].addAll({
      'expiresAt': deadline.toUtc().toIso8601String(),
      'status': 'requested',
      'approvedAt': null,
    });
    await openApp(tester, '/support?id=case-0', api: api);
    expect(find.textContaining('Waiting for the owner until'), findsOneWidget);
    expect(find.text('School summary'), findsNothing);
    await tester.pump(deadline.difference(clock.now()));
    await tester.pump();
    expect(find.text('Request access'), findsOneWidget);
    expect(find.text('School summary'), findsNothing);
    await openApp(tester, '/support/access?id=another-approval', api: api);
    expect(find.text('Read school data'), findsNothing);
    expect(find.text('End this access'), findsNothing);
    expect(api.calls.where((path) => path.endsWith('/support/read')), isEmpty);
  });

  testWidgets('ending access from the grants panel clears the result and the linked case', (
    tester,
  ) async {
    final api = await openApp(tester, '/support/access?id=grant-0');
    await tap(tester, find.widgetWithText(OutlinedButton, 'School summary'));
    expect(find.text('Location'), findsOneWidget);
    await tap(tester, find.text('End this access'));
    expect(find.text('Location'), findsNothing);
    await tap(tester, find.widgetWithText(FilledButton, 'End access'));
    expect(api.grants.first['status'], 'revoked');
    expect(find.text('Read school data'), findsNothing);
    await openApp(tester, '/support?id=case-0', api: api);
    expect(find.text('Request access'), findsOneWidget);
    expect(find.text('Location'), findsNothing);
    expect(api.calls.where((path) => path.endsWith('/support/read')), hasLength(1));
  });

  testWidgets('leaving a case releases its result and a later approval keeps its deadline', (
    tester,
  ) async {
    final (api, first) = oneMinuteGrant();
    await openApp(tester, '/support?id=case-0', api: api);
    await tap(tester, find.widgetWithText(OutlinedButton, 'School summary'));
    expect(find.text('Location'), findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    expect(find.text('Location'), findsNothing);
    api.grants.insert(0, {
      ...api.grants.first,
      'id': 'new-approval',
      'actions': ['school.structure'],
      'expiresAt': first.add(const Duration(minutes: 1)).toUtc().toIso8601String(),
    });
    await tap(tester, find.text('Les parents ne reçoivent plus les bulletins'));
    await tap(tester, find.widgetWithText(OutlinedButton, 'Structure counts'));
    expect(find.text('Grade levels'), findsOneWidget);
    await tester.pump(first.difference(clock.now()));
    await tester.pump();
    expect(find.text('Grade levels'), findsOneWidget);
    expect(find.text('Location'), findsNothing);
    expect(api.calls.where((path) => path.endsWith('/support/read')), hasLength(2));
  });
}
