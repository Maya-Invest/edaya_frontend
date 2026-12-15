@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:edaya_admin/main.dart';
import 'package:edaya_admin/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_integration_tests/edaya_integration_tests.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'admin_harness.dart';

void main() {
  AdminBinding();
  LevitFlutter.ensureInitialized();
  late PlatformClient admin;
  setUpAll(() async {
    if (Platform.environment['EDAYA_INTEGRATION_TESTS'] != '1' ||
        api != 'http://127.0.0.1:14987' ||
        Platform.environment['EDAYA_TEST_OTP_FILE'] == null) {
      throw StateError('Use test rust admin with the disposable Admin Worker');
    }
    admin = platform(await login(adminEmail));
    expect((await admin.me()).kind, 'platform');
  });

  testWidgets(
    '[admin.login] signs in through the form and returns to the requested directory',
    (tester) async {
      final auth = account();
      await openAdmin(tester, auth, '/users');
      await until(tester, find.text('Email address'));
      await tester.enterText(find.byType(TextField).first, adminEmail);
      final since = DateTime.now();
      await press(tester, 'Continue');
      await until(tester, find.text('Verification code'));
      await tester.enterText(
        find.byType(TextField).last,
        await capturedOtp(adminEmail, 'email', since),
      );
      await press(tester, 'Continue');
      await until(tester, find.text('Add operator'));
      await press(tester, 'View');
      await press(tester, 'Close');
      expect(find.text('Add operator'), findsOneWidget);
    },
  );

  testWidgets('[admin.operator] creates a restricted operator through Admin', (
    tester,
  ) async {
    const email = 'created@edaya.test';
    await login(email);
    await openAdmin(tester, await login(adminEmail), '/users');
    await press(tester, 'Add operator');
    await until(tester, find.text('Verified account email'));
    await tester.enterText(find.byType(TextField).last, email);
    await press(tester, 'Inspect notification deliveries');
    await press(tester, 'Save access');
    await until(tester, find.text(email));
    expect(
      (await admin.list()).singleWhere((r) => r.email == email).permissions,
      [readLogs],
    );
  });

  Future<Json> saveSettings(Json snapshot, bool notify) => admin.updateSettings(
    command({
      'revision': snapshot['revision'],
      'reason': 'Channel policy verification',
      'settings': mergeSettings(snapshot, {
        'notifyWhatsapp': notify,
      }, settingsSections.singleWhere((r) => r['id'] == 'notifications')),
    }),
  );

  test(
    '[admin.settings] updates the notification policy with a fresh revision',
    () async {
      final before = await admin.getSettings({});
      final updated = await saveSettings(before, !before.notifyWhatsapp!);
      expect(updated['revision'], greaterThan(before.revision));
      final saved = await admin.getSettings({});
      expect(saved.notifyWhatsapp, !before.notifyWhatsapp!);
      expect(saved.sparkEnabled, false);
      await saveSettings(saved, before.notifyWhatsapp!);
    },
  );

  test(
    '[admin.conflict] a stale update cannot overwrite the newer policy',
    () async {
      final draft = await admin.getSettings({});
      final updated = await saveSettings(draft, !draft.notifyWhatsapp!);
      await expectLater(
        saveSettings(draft, draft.notifyWhatsapp!),
        throwsA(status(409)),
      );
      expect((await admin.getSettings({})).revision, updated['revision']);
      await saveSettings(updated, draft.notifyWhatsapp!);
    },
  );

  test(
    '[admin.organization] assigns a school, suspends and restores it',
    () async {
      final org = await admin.saveOrganization(
        command({
          'id': uuid(),
          'revision': 0,
          'organization': {
            'name': 'Test organization',
            'email': 'contact@edaya.test',
            'phone': null,
            'address': null,
            'archived': false,
          },
        }),
      );
      await changeAccess(admin, school, false, organization: org.id);
      final rows = await admin.listSchools({'organizationId': org.id});
      expect(rows.items.single.id, school);
      expect(rows.items.single.policy.active, false);
      await changeAccess(admin, school, true, organization: org.id);
      expect(
        (await admin.listSchools({'active': true})).items.map((r) => r.id),
        contains(school),
      );
    },
  );

  test('[admin.invite] sends an email invitation and revokes it', () async {
    const email = 'revoked@edaya.test';
    final since = DateTime.now();
    final invite = await admin.issueCreationInvitation(
      command({'email': email, 'locale': 'en'}),
    );
    final token = await capturedOtp(email, 'invitation_email', since);
    final current = (await admin.listCreationInvitations({
      'search': email,
    })).items.single;
    expect(current.id, invite.id);
    final revoked = await admin.actCreationInvitation(
      revision(current, {'action': 'revoke'}),
    );
    expect(revoked.status, 'revoked');
    await expectLater(
      account().verifyInvitation(token),
      throwsA(isA<ApiError>()),
    );
  });

  test(
    '[admin.resend] inspects an invitation and verifies fresh delivery',
    () async {
      const email = 'resend@edaya.test';
      final since = DateTime.now();
      await admin.issueCreationInvitation(command({'email': email}));
      final original = await capturedOtp(email, 'invitation_email', since);
      final current = (await admin.listCreationInvitations({
        'search': email,
      })).items.single;
      final resent = DateTime.now();
      final next = await admin.actCreationInvitation(
        revision(current, {'action': 'resend'}),
      );
      expect(next.deliveryVersion, greaterThan(current.deliveryVersion));
      expect(
        await capturedOtp(email, 'invitation_email', resent) != original,
        true,
      );
    },
  );

  test(
    '[admin.integration] edits, rotates and revokes access without exposing secrets',
    () async {
      final scopes = (await admin.permissionCatalog()).items
          .where((r) => r.s2sAccess == 'read')
          .map((r) => r.permission)
          .take(2)
          .toList();
      final config = {
        'actionScopes': scopes.take(1).toList(),
        'accessClass': 'read',
        'expiresAt': null,
      };
      final created = await admin.createIntegration(
        command({...config, 'clientId': 'test-client', 'schoolId': school}),
      );
      expect(created.apiKey.length, greaterThan(20));
      final updated = await admin.updateIntegration(
        revision(created, {
          ...config,
          'actionScopes': scopes,
          'reason': 'Edit access',
        }),
      );
      expect(updated.actionScopes, unorderedEquals(scopes));
      final rotated = await admin.rotateIntegration(
        revision(updated, {'reason': 'Rotate access'}),
      );
      expect(
        rotated.apiKey.isNotEmpty && rotated.apiKey != created.apiKey,
        true,
      );
      await admin.revokeIntegration(
        revision(rotated, {'reason': 'Revoke access'}),
      );
      final rows = await admin.listIntegrations({});
      expect(rows.items.singleWhere((r) => r.id == created.id).isActive, false);
      for (final secret in [created.apiKey, rotated.apiKey]) {
        expect(jsonEncode(rows).contains(secret), false);
      }
    },
  );

  test(
    '[admin.support] records an internal note and requires consent before reads',
    () async {
      final ticket = await admin.createSupportCase(
        command({
          'schoolId': school,
          'subject': 'Test request',
          'description': 'Support for school',
        }),
      );
      final reply = await admin.replySupportCase(
        revision(ticket, {'text': 'Private note', 'internal': true}),
      );
      expect(reply.replies.last['internal'], true);
      final grant = await admin.requestSupportGrant(
        command({
          'caseId': ticket.id,
          'actions': ['school.summary'],
          'minutes': 30,
        }),
      );
      expect(grant.status, 'requested');
      await expectLater(
        admin.readSupport(
          command({'grantId': grant.id, 'action': 'school.summary'}),
        ),
        throwsA(status(403)),
      );
    },
  );

  test(
    '[admin.diagnostics] revokes active customer sessions and confirms persistence',
    () async {
      const email = 'customer@edaya.test';
      final customer = await login(email);
      final inspected = await admin.inspectAccount(command({'email': email}));
      expect(inspected.activeSessions, greaterThan(0));
      await admin.revokeAccountSessions(
        command({
          'subjectId': inspected.subjectId,
          'reason': 'End customer sessions',
        }),
      );
      expect(
        (await admin.inspectAccount(command({'email': email}))).activeSessions,
        0,
      );
      expect((await customer.getSession()).data, isNull);
    },
  );

  test(
    '[admin.delivery] inspects a notification as platform without school scope',
    () async {
      final row = (await admin.listNotificationDeliveries(
        {},
      )).items.singleWhere((r) => r.id == 'browser-delivery');
      final inspection = await admin.inspectNotificationDelivery({
        'deliveryId': row.id,
        'schoolId': row.schoolId,
      });
      expect(inspection.delivery.title, 'Browser notification');
      expect(inspection.contactsMasked, true);
    },
  );

  testWidgets(
    '[admin.activity] opens the audit detail and returns to the log',
    (tester) async {
      await admin.inspectAccount(command({'email': adminEmail}));
      await openAdmin(tester, await login(adminEmail), '/activity');
      await press(tester, 'View');
      await press(tester, 'Close');
      await until(tester, find.text('View'));
    },
  );

  test(
    '[admin.ownership] accepts a school, saves preferences and transfers ownership',
    () async {
      final owner = await createSchool(admin, 'Transfer school');
      final settings = await post(
        owner,
        'school-administration/preferences/get',
        {},
      );
      final changed = await post(
        owner,
        'school-administration/preferences/update',
        command({
          'revision': settings['revision'],
          'preferences': {
            ...settings['preferences'] as Json,
            'automaticInvitations': false,
          },
        }),
      );
      expect(changed['preferences']['automaticInvitations'], false);
      const email = 'next-owner@edaya.test';
      final since = DateTime.now();
      await post(
        owner,
        'school-administration/ownership/start',
        command({'email': email, 'locale': 'en'}),
      );
      final next = await claim(email, since, 'school-ownership');
      final id = owner.getSchoolId!()!;
      final transfers = await post(
        transport(next, id),
        'school-administration/ownership/list',
        {},
      );
      expect((transfers['items'] as List).single['status'], 'consumed');
      final row = (await admin.listSchools(
        {},
      )).items.singleWhere((r) => r.id == id);
      expect(row.ownerSubjectId, (await next.getSession()).data!.user.id);
    },
  );

  test(
    '[admin.consent] reads only with owner consent and supports suspended schools',
    () async {
      final owner = await createSchool(admin, 'Consent school');
      final ticket = await post(
        owner,
        'school-administration/support/create',
        command({
          'subject': 'Request assistance',
          'description': 'Consent check',
        }),
      );
      final grant = await admin.requestSupportGrant(
        command({
          'caseId': ticket['id'],
          'actions': ['school.summary'],
          'minutes': 30,
        }),
      );
      final allowed = await post(
        owner,
        'school-administration/support/decide-access',
        revision(grant, {'decision': 'approve'}),
      );
      Future<Json> read() => admin.readSupport(
        command({'grantId': grant.id, 'action': 'school.summary'}),
      );
      expect(jsonEncode((await read())['summary']), contains('Consent school'));
      await post(
        owner,
        'school-administration/support/decide-access',
        revision(allowed, {'decision': 'revoke'}),
      );
      await expectLater(read(), throwsA(status(403)));
      await changeAccess(admin, grant.schoolId, false);
      try {
        final reply = await post(
          owner,
          'school-administration/support/reply',
          revision(ticket, {'text': 'Need help while suspended'}),
        );
        expect(reply['replies'].last['text'], 'Need help while suspended');
      } finally {
        await changeAccess(admin, grant.schoolId, true);
      }
    },
  );

  testWidgets(
    '[admin.reader] restricts a phone-sized operator to notification inspection',
    (tester) async {
      const email = 'reader@edaya.test';
      final auth = await login(email);
      await admin.create(
        command({
          'email': email,
          'permissions': [readLogs],
        }),
      );
      await openAdmin(tester, auth, '/users', width: 390);
      await until(tester, find.text('Access denied'));
      expect(find.text('Add operator'), findsNothing);
      final client = platform(auth);
      expect((await client.listNotificationDeliveries({})).items, isNotEmpty);
      await expectLater(client.list(), throwsA(status(403)));
    },
  );

  test(
    '[admin.deactivation] deactivating an operator removes access',
    () async {
      const email = 'former@edaya.test';
      final auth = await login(email);
      final assigned = await admin.create(
        command({
          'email': email,
          'permissions': [readLogs],
        }),
      );
      expect((await platform(auth).me()).actorId, assigned.id);
      await admin.updateOperator(
        revision(assigned, {
          'active': false,
          'permissions': [readLogs],
          'reason': 'Access ended',
        }),
      );
      await expectLater(platform(auth).me(), throwsA(status(401)));
    },
  );

  testWidgets('[admin.denied] a nonoperator cannot open the workspace', (
    tester,
  ) async {
    await openAdmin(tester, await login('outsider@edaya.test'), '/');
    await until(tester, find.text('Platform access required'));
    expect(find.byType(Workspace), findsNothing);
  });

  test(
    '[admin.registration] registering an account grants no platform permissions',
    () async {
      final auth = account();
      expect(
        (await emailProof(auth, 'registration@edaya.test')).error?.code,
        'registration_required',
      );
      expect(
        (await auth.completeRegistration(auth.registration!, null)).isSuccess,
        true,
      );
      await expectLater(platform(auth).me(), throwsA(status(401)));
    },
  );

  test(
    '[admin.phone] checks the real phone challenge status and signs in without admission',
    () async {
      final auth = account();
      const phone = '+2250700009213';
      final since = DateTime.now();
      expect(
        (await auth.sendOtp(value: phone, channel: 'phone')).isSuccess,
        true,
      );
      final state = (await auth.otpStatus()).data!;
      expect(state.lifecycle, 'pending');
      final code = await capturedOtp(phone, state.channel, since);
      expect((await auth.verifyOtp(code)).isSuccess, true);
      await expectLater(platform(auth).me(), throwsA(status(401)));
    },
  );

  testWidgets('[admin.theme] applies a dark theme to the live account page', (
    tester,
  ) async {
    final session = await openAdmin(
      tester,
      await login(adminEmail),
      '/account',
    );
    await until(tester, find.byTooltip('Color mode'));
    await tester.tap(find.byTooltip('Color mode').first);
    await press(tester, 'Dark');
    await tester.pumpAndSettle();
    expect(session.mode, 'dark');
    expect(
      Theme.of(tester.element(find.byType(Scaffold).last)).brightness,
      Brightness.dark,
    );
  });

  testWidgets(
    '[admin.preset] cancels API selection without losing the live operator',
    (tester) async {
      final session = await openAdmin(
        tester,
        await login(adminEmail),
        '/account',
      );
      await press(tester, 'API settings');
      await press(tester, 'Cancel');
      expect(session.auth.baseUrl, api);
      expect((await session.client.me()).email, adminEmail);
    },
  );

  testWidgets(
    '[admin.responsive] renders the live directory across breakpoints and locales',
    (tester) async {
      final session = await openAdmin(
        tester,
        await login(adminEmail),
        '/tenants',
      );
      await until(tester, find.textContaining('Browser School'));
      for (final width in [1440, 1179, 768, 390]) {
        final size = Size(width.toDouble(), 960);
        tester.view.physicalSize = size;
        await tester.binding.setSurfaceSize(size);
        for (final locale in ['en', 'fr']) {
          session.select('locale', locale);
          await tester.pumpAndSettle();
          expect(find.textContaining('Browser School'), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  test(
    '[admin.authenticator] verifies an enrolled authenticator with a fresh time step',
    () async {
      const email = 'factor@edaya.test';
      final auth = await login(email);
      expect((await auth.beginTotpEnrollment()).isSuccess, true);
      final secret = auth.enrollmentSecret!;
      expect(
        (await auth.confirmTotp(authenticatorCode(secret))).isSuccess,
        true,
      );
      await auth.signOut();
      const offset = Duration(seconds: 35);
      await setIntegrationClockOffset(offset);
      addTearDown(() => setIntegrationClockOffset(Duration.zero));
      expect((await emailProof(auth, email)).error?.code, 'totp_required');
      expect(
        (await auth.verifyTotp(
          authenticatorCode(secret, at: DateTime.now().add(offset)),
        )).isSuccess,
        true,
      );
    },
  );

  // The disposable Worker enforces this policy for all subsequent Admin logins.
  test(
    '[admin.recovery] requires MFA enrollment and rotates recovery codes',
    () async {
      final auth = account();
      final policy = await auth.httpClient.post(
        Uri.parse('$api/__fixture/require-mfa'),
      );
      expect(policy.statusCode, 200);
      String? recovery;
      for (final recovering in [false, true]) {
        final result = await emailProof(auth, adminEmail);
        if (recovering) {
          expect(result.error?.code, 'totp_required');
          expect(
            (await auth.recover(recovery!)).error?.code,
            'enrollment_required',
          );
        } else {
          expect(result.error?.code, 'enrollment_required');
        }
        expect((await auth.beginTotpEnrollment()).isSuccess, true);
        expect(
          (await auth.confirmTotp(
            authenticatorCode(auth.enrollmentSecret!),
          )).isSuccess,
          true,
        );
        expect(
          auth.recoveryCodes.isNotEmpty && auth.recoveryCodes.first != recovery,
          true,
        );
        recovery = auth.recoveryCodes.first;
        expect((await platform(auth).me()).email, adminEmail);
        await auth.signOut();
      }
    },
  );
}
