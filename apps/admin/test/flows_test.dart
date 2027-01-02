import 'package:edaya_admin/core/scope.dart';
import 'package:edaya_admin/demo/demo_api.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

String location(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).first).nav.location.toString();

void main() {
  testWidgets('an old operations link survives sign-in and a reload', (tester) async {
    const old = '/operations?tab=jobs&status=failed&detail=j1&offset=25#job';
    const target = '/jobs?status=failed&id=j1&offset=25#job';
    await openApp(tester, old, signedIn: false);
    final login = Uri.parse(location(tester));
    expect(login.path, '/login');
    expect(login.queryParameters['returnTo'], target);
    await openApp(tester, login.toString());
    expect(location(tester), target);
    await openApp(tester, target);
    expect(location(tester), target);
  });

  testWidgets('a closed support case opens from both the old and current bookmark', (tester) async {
    const target = '/support?view=all&id=case-6#discussion';
    for (final path in ['/support?detail=case-6#discussion', target]) {
      await openApp(tester, path);
      expect(find.text('Le logo imprimé est de mauvaise qualité.'), findsOneWidget);
      expect(location(tester), target);
    }
  });

  testWidgets('suspends a school with a reason and records it', (tester) async {
    final api = await openApp(tester, '/schools?id=school-005');
    await tap(tester, find.text('Suspend access'));
    await tap(tester, find.widgetWithText(FilledButton, 'Suspend access'));
    expect(find.text('Fill in this field.'), findsOneWidget);
    expect(api.schools[5]['policy']['active'], isTrue);
    await type(tester, 'reason', 'Requested by the owner');
    await tap(tester, find.widgetWithText(FilledButton, 'Suspend access'));
    expect(api.schools[5]['policy']['active'], isFalse);
    expect(api.schools[5]['policy']['organizationId'], isNull);
    expect(find.text('Restore access'), findsOneWidget);
    expect(find.textContaining('is suspended'), findsOneWidget);
    expect(api.activity.first['reason'], 'Requested by the owner');
  });

  testWidgets('keeps the entry on a conflict and never overwrites', (tester) async {
    final api = await openApp(tester, '/schools?id=school-005');
    await tap(tester, find.text('Suspend access'));
    api.schools[5]['revision'] = 99;
    await type(tester, 'reason', 'Requested by the owner');
    for (var i = 0; i < 2; i++) {
      await tap(tester, find.widgetWithText(FilledButton, 'Suspend access'));
      expect(find.textContaining('Someone else changed this'), findsOneWidget);
    }
    expect(find.text('Requested by the owner'), findsOneWidget);
    expect(api.schools[5]['policy']['active'], isTrue);
  });

  testWidgets('asks before losing an unsaved form, also on navigation', (tester) async {
    await openApp(tester, '/schools?id=school-005');
    await tap(tester, find.text('Suspend access'));
    await type(tester, 'reason', 'Half a thought');
    await tap(tester, find.text('Organizations'));
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, find.text('Keep editing'));
    expect(find.text('Half a thought'), findsOneWidget);
    expect(location(tester), startsWith('/schools'));
    await tap(tester, find.text('Organizations'));
    await tap(tester, find.text('Discard'));
    expect(location(tester), '/organizations');
  });

  testWidgets('a retry after a lost answer reuses the request id', (tester) async {
    final api = await openApp(tester, '/organizations?new=1');
    api.failures['/core/platform/organizations/save'] = ApiError(503, {'code': 'UNAVAILABLE'});
    final before = api.organizations.length;
    await type(tester, 'name', 'New group');
    await tap(tester, find.widgetWithText(FilledButton, 'Add organization').last);
    expect(find.textContaining('UNAVAILABLE'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Add organization').last);
    expect(api.organizations.length, before + 1);
    expect(location(tester), '/organizations');
  });

  testWidgets('shows an API key once and drops it', (tester) async {
    await openApp(tester, '/integrations?id=integration-0');
    await tap(tester, find.text('Rotate key'));
    await type(tester, 'reason', 'Yearly rotation');
    await tap(tester, find.text('Rotate and show key'));
    expect(find.text('demo-key-not-a-secret-either'), findsOneWidget);
    await tap(tester, find.text('Integrations'));
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tap(tester, find.text('Keep editing'));
    await tap(tester, find.text('I saved the key'));
    expect(find.text('demo-key-not-a-secret-either'), findsNothing);
  });

  testWidgets('sends an internal note without sharing it', (tester) async {
    final api = await openApp(tester, '/support?id=case-0');
    await tap(tester, find.text('Internal note').last);
    await tester.enterText(find.byKey(const ValueKey('reply')), 'Check the template first');
    await tap(tester, find.text('Save note'));
    final reply = (api.cases.first['replies'] as List).last;
    expect(reply['internal'], isTrue);
    expect(find.text('Check the template first'), findsOneWidget);
  });

  testWidgets('changes one settings section and keeps the rest', (tester) async {
    final api = await openApp(tester, '/settings');
    final before = {...api.settings};
    await tap(tester, find.widgetWithText(TextButton, 'Edit').at(1));
    await type(tester, 'creationInvitationTtlDays', '31');
    await type(tester, 'reason', 'Rural schools');
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Choose between 1 and 30.'), findsOneWidget);
    await type(tester, 'creationInvitationTtlDays', '21');
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(api.settings, {...before, 'creationInvitationTtlDays': 21, 'revision': 13});
  });

  for (final (section, field, invalid) in [
    (3, 'accountInvitationTtlDays', '0'),
    (6, 'ownershipTransferTtlDays', '31'),
  ]) {
    testWidgets('rejects invalid $field without changing another policy', (tester) async {
      final api = await openApp(tester, '/settings');
      final before = {...api.settings};
      await tap(tester, find.widgetWithText(TextButton, 'Edit').at(section));
      await type(tester, field, invalid);
      await type(tester, 'reason', 'Review validity');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Choose between 1 and 30.'), findsOneWidget);
      expect(api.settings, before);
      await type(tester, field, '22');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(api.settings, {...before, field: 22, 'revision': 13});
    });
  }

  testWidgets('cancelling channel changes preserves the existing policy', (tester) async {
    final api = await openApp(tester, '/settings');
    final before = {...api.settings};
    await tap(tester, find.widgetWithText(TextButton, 'Edit').at(5));
    await tap(tester, find.byKey(const ValueKey('field-notifyEmail')));
    await tap(tester, find.text('Cancel'));
    await tap(tester, find.text('Discard'));
    expect(api.settings, before);
    expect(find.byKey(const ValueKey('field-notifyEmail')), findsNothing);
  });

  testWidgets('a failed delivery inspection recovers the selected channel history', (tester) async {
    final api = DemoApi(latency: Duration.zero);
    api.failures['/core/platform/notification-deliveries/inspect'] = ApiError(503, {});
    await openApp(
      tester,
      '/operations?tab=notifications&outcome=failed&channel=whatsapp&delivery=delivery-0000',
      api: api,
    );
    expect(find.textContaining('provider_timeout'), findsNothing);
    await tap(tester, find.text('Retry'));
    expect(find.textContaining('provider_timeout'), findsOneWidget);
    expect(find.textContaining('template_rejected'), findsWidgets);
    expect(find.text('+224 6•• •• •• 41'), findsOneWidget);
    expect(location(tester), '/deliveries?channel=whatsapp&outcome=failed&id=delivery-0000');
  });

  testWidgets('cancelling a retry leaves all jobs unchanged and preserves ineligible jobs', (
    tester,
  ) async {
    final api = await openApp(tester, '/jobs?id=job-0');
    final before = [
      for (final job in api.jobs) {...job},
    ];
    await tap(tester, find.widgetWithText(FilledButton, 'Retry'));
    await type(tester, 'reason', 'Review only');
    await tap(tester, find.text('Cancel'));
    await tap(tester, find.text('Discard'));
    expect(api.jobs, before);
    for (final id in ['job-3', 'job-4', 'job-5']) {
      await openApp(tester, '/jobs?id=$id', api: api);
      expect(find.text('This job cannot be retried from here.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsNothing);
    }
    expect(api.calls.where((c) => c.endsWith('operations/retry')), isEmpty);
  });

  testWidgets('retries every eligible job on the page with one reason', (tester) async {
    final api = await openApp(tester, '/jobs');
    await tap(tester, find.text('Retry these 3'));
    await type(tester, 'reason', 'Template fixed');
    await tap(tester, find.text('Retry all'));
    expect(api.jobs.where((j) => j['retryable'] == true), isEmpty);
    expect(api.calls.where((c) => c.endsWith('operations/retry')).length, 3);
  });

  testWidgets('filters live in the address and old addresses still work', (tester) async {
    await openApp(tester, '/operations?tab=jobs&retryable=true&detail=job-0');
    expect(location(tester), '/jobs?retryable=true&id=job-0');
    await openApp(tester, '/tenants?tab=organizations&access=suspended');
    expect(find.text('Collège Saint-Exemple'), findsOneWidget);
    expect(find.text('Lycée Horizon'), findsNothing);
  });

  testWidgets('hides pages and actions without the permission', (tester) async {
    final api = DemoApi(
      latency: Duration.zero,
      permissions: const {'PLATFORM_SUPPORT_READ', 'PLATFORM_SCHOOL_READ'},
    );
    await openApp(tester, '/schools?id=school-005', api: api);
    expect(find.text('Suspend access'), findsNothing);
    expect(find.text('Operators'), findsNothing);
    expect(find.text('Change organization'), findsNothing);
    expect(find.text('Organizations'), findsNothing);
    await openApp(
      tester,
      '/operators',
      api: DemoApi(latency: Duration.zero, permissions: const {'PLATFORM_SCHOOL_READ'}),
    );
    expect(find.text('You do not have access to this page'), findsOneWidget);
  });

  testWidgets('an overview without figures offers pages instead', (tester) async {
    final api = DemoApi(latency: Duration.zero, permissions: const {'PLATFORM_SCHOOL_READ'});
    await openApp(tester, '/', api: api);
    expect(api.calls.where((c) => c.endsWith('metrics/get')), isEmpty);
    expect(find.byType(LoadingState), findsNothing);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Schools'));
    expect(location(tester), '/schools');
  });

  testWidgets('permissions lost mid-session close what they opened', (tester) async {
    final api = await openApp(tester, '/integrations?id=integration-0');
    await tap(tester, find.text('Rotate key'));
    await type(tester, 'reason', 'Yearly rotation');
    await tap(tester, find.text('Rotate and show key'));
    api.permissions = const {'PLATFORM_SCHOOL_READ'};
    api.failures['/core/platform/metrics/attention'] = ApiError(403, {'code': 'FORBIDDEN'});
    tester.element(find.byType(Scaffold).first).attention.refresh();
    await settle(tester);
    expect(find.text('demo-key-not-a-secret-either'), findsNothing);
    expect(find.text('You do not have access to this page'), findsOneWidget);
  });

  testWidgets('finds a school from anywhere with the keyboard', (tester) async {
    await openApp(tester, '/settings');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'baobab');
    await settle(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(location(tester), startsWith('/schools'));
    expect(find.text('Rules in force'), findsOneWidget);
  });

  testWidgets('the keyboard can skip the navigation', (tester) async {
    await openApp(tester, '/schools');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await settle(tester, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 3);
    final focus = FocusManager.instance.primaryFocus!;
    expect(focus.rect.left, greaterThan(236));
  });

  testWidgets('closing a case without typing leaves cleanly', (tester) async {
    await openApp(tester, '/support?id=case-0');
    await tap(tester, find.byTooltip('Close'));
    expect(tester.takeException(), isNull);
    expect(location(tester), '/support');
  });

  testWidgets('an expired approval cannot expose school data via an old access link', (
    tester,
  ) async {
    await openApp(tester, '/support?tab=access&detail=grant-2');
    expect(location(tester), '/support/access?id=grant-2');
    expect(find.text('Expired'), findsWidgets);
    expect(find.text('Read school data'), findsNothing);
    expect(find.text('School summary'), findsNothing);
    await openApp(tester, '/support/access?id=grant-0');
    expect(find.text('School summary'), findsOneWidget);
  });

  testWidgets('settling a case ends the access it allowed', (tester) async {
    final api = await openApp(tester, '/support?view=all&id=case-0');
    expect(find.textContaining('You can read until'), findsOneWidget);
    await tap(tester, find.textContaining('Status  '));
    await tap(tester, find.text('Resolved').last);
    expect(api.grants.first['status'], 'revoked');
    expect(find.textContaining('You can read until'), findsNothing);
  });

  testWidgets('names people by operator and by account', (tester) async {
    final api = await openApp(tester, '/operators?id=operator-ibrahim');
    await tap(tester, find.text('What they changed'));
    expect(location(tester), '/audit?actorId=subject-ibrahim');
    expect(find.text('ibrahim@demo.edaya.test'), findsWidgets);
    final registered = api.activity.firstWhere((a) => a['actorId'] == 'subject-owner');
    await openApp(tester, '/audit?id=${registered['id']}', api: api);
    expect(find.text('School account'), findsWidgets);
  });

  testWidgets('says when no account uses an email', (tester) async {
    await openApp(tester, '/accounts');
    await tester.enterText(find.byType(TextField).first, 'unknown@demo.test');
    await tap(tester, find.text('Look up'));
    expect(find.text('No account uses this email'), findsOneWidget);
  });

  testWidgets('looks up an account without putting the email in the address', (tester) async {
    final api = await openApp(tester, '/accounts');
    expect(api.calls.where((c) => c.contains('accounts')), isEmpty);
    await tester.enterText(find.byType(TextField).first, 'parent@demo.test');
    await tap(tester, find.text('Look up'));
    expect(find.text('+224 600 00 00 00'), findsOneWidget);
    expect(location(tester), '/accounts');
    await tap(tester, find.text('Sign out everywhere'));
    await type(tester, 'reason', 'Lost phone');
    await tap(tester, find.widgetWithText(FilledButton, 'Sign out everywhere'));
    expect(find.textContaining('Signed out everywhere'), findsOneWidget);
  });

  group('sign-in', () {
    Future<void> request(WidgetTester tester, String email) async {
      await openApp(tester, '/jobs?status=dead', signedIn: false);
      await settle(tester);
      expect(location(tester), startsWith('/login?returnTo='));
      await tester.enterText(find.byType(TextField).first, email);
      await tap(tester, find.byType(Checkbox));
      await tap(tester, find.text('Send me a code'));
    }

    Future<void> code(WidgetTester tester, [String value = '246810']) async {
      await tester.enterText(find.byType(TextField).first, value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester, 24);
    }

    testWidgets('[admin.login] returns to the page that asked for it', (tester) async {
      await request(tester, 'amina@demo.edaya.test');
      await code(tester, '000000');
      expect(find.textContaining('wrong or has expired'), findsOneWidget);
      await code(tester);
      expect(location(tester), '/jobs?status=dead');
    });

    testWidgets('[admin.authenticator] sets up an authenticator and shows recovery codes once', (
      tester,
    ) async {
      await request(tester, 'setup@demo.edaya.test');
      await code(tester);
      expect(find.text('DEMOKEYDEMOKEYDEMOKEYDEMOKEYDEMO'), findsOneWidget);
      await code(tester);
      expect(find.textContaining('demo-0-not-a-real'), findsOneWidget);
      await tap(tester, find.text('I saved my codes'));
      await settle(tester, 24);
      expect(location(tester), '/jobs?status=dead');
    });

    testWidgets('[admin.registration] explains when no account can be created', (tester) async {
      await request(tester, 'stranger@demo.edaya.test');
      await code(tester);
      expect(find.text('No account found'), findsOneWidget);
      expect(find.text('Create account'), findsNothing);
    });

    testWidgets('[admin.recovery] a recovery code leads to a new authenticator', (tester) async {
      await request(tester, 'totp@demo.edaya.test');
      await code(tester);
      await tap(tester, find.text('Use a recovery code'));
      await code(tester, 'demo-0-not-a-real-recovery-code-0000000000000');
      expect(find.text('Protect your account'), findsOneWidget);
      await code(tester);
      await tap(tester, find.text('I saved my codes'));
      await settle(tester, 24);
      expect(location(tester), '/jobs?status=dead');
    });
  });
}
