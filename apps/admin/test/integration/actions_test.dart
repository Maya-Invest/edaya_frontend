@Tags(['integration'])
library;

import 'package:edaya_admin/core/scope.dart';
import 'package:edaya_admin/core/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart' show ApiError, PlatformClient;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'server.dart';

class _Actions {
  _Actions(this.tester);
  final WidgetTester tester;

  Future<T> ask<T>(Future<T> Function() call) async => (await tester.runAsync(call)) as T;
  Future<Json> row(Future<Object?> Function() list, String id) async {
    final answer = await ask(list);
    final rows = answer is Map ? answer['items'] as List : answer! as List;
    return rows.cast<Json>().firstWhere((r) => r['id'] == id);
  }

  Future<void> open(String path, [Map<String, String?> query = const {}]) async {
    tester.element(find.byType(Scaffold).first).nav.open(path, query);
    await settle(tester);
    await idle(tester);
  }

  Future<void> press(String label, {Type? kind}) async {
    final target = kind == null ? find.text(label) : find.widgetWithText(kind, label);
    await wait(tester, target);
    await tap(tester, target.last);
    await idle(tester);
    expect(tester.takeException(), isNull, reason: label);
  }

  Future<void> submit(String label) async {
    await press(label, kind: FilledButton);
    await settle(tester, 20);
    expect(find.textContaining('refused this request'), findsNothing, reason: label);
    expect(find.textContaining('This is not allowed now'), findsNothing, reason: label);
    debugPrint('done: $label');
  }
}

/// Every change an operator can make, through the pages, then read back from
/// the server.
void main() {
  testWidgets(
    '[admin.consent] invitation and support actions honor cancellation, revision and consent',
    (tester) async {
      final data = Seeded();
      await tester.runAsync(data.fill);
      final admin = data.admin;
      await enter(tester);

      final actions = _Actions(tester);
      final ask = actions.ask;
      final row = actions.row;
      final open = actions.open;
      final press = actions.press;
      final submit = actions.submit;
      final observer = PlatformClient(transport(await ask(() => signIn(Seeded.reader))));
      final forbidden = throwsA(isA<ApiError>().having((e) => e.status, 'status', 403));
      final conflict = throwsA(isA<ApiError>().having((e) => e.status, 'status', 409));

      // Invitations.
      await open('/invitations');
      await press('Invite by email');
      final guest = 'guest-${newRequestId().substring(0, 8)}@edaya.test';
      await type(tester, 'email', 'invalid-address');
      await press('Send invitation', kind: FilledButton);
      expect(find.textContaining('Enter an email address'), findsOneWidget);
      await type(tester, 'email', guest);
      await press('Cancel');
      await press('Discard');
      expect((await ask(() => admin.listCreationInvitations({'search': guest}))).items, isEmpty);
      await press('Invite by email');
      await type(tester, 'email', guest);
      await submit('Send invitation');
      Future<Json> invitation() async =>
          ((await ask(() => admin.listCreationInvitations({'search': guest, 'limit': 5})))['items']
                      as List)
                  .single
              as Json;
      final issued = await invitation();
      await open('/invitations', {'id': issued['id'] as String});
      for (final action in ['Send again', 'Revoke']) {
        await press(action);
        await press('Cancel');
        expect(await invitation(), issued);
      }
      await press('Send again');
      await submit('Send again');
      final resent = await invitation();
      expect(resent['deliveryVersion'], 2);
      await expectLater(
        admin.actCreationInvitation(
          command({'id': issued['id'], 'revision': issued['revision'], 'action': 'resend'}),
        ),
        conflict,
      );
      expect(await invitation(), resent);
      await press('Revoke');
      await submit('Revoke invitation');
      expect((await invitation())['status'], 'revoked');

      // Support cases, replies and consent.
      Future<Json> ticket() => row(() => admin.listSupportCases({'limit': 100}), data.openCase);
      await open('/support', {'id': data.openCase});
      await press('Priority  Normal');
      await press('Urgent');
      expect((await ticket())['priority'], 'urgent');
      await press('Assigned to  Nobody');
      await press('Me');
      expect((await ticket())['assigneeId'], (await ask(admin.me)).actorId);
      expect(find.text('Assigned to  $adminEmail'), findsOneWidget);
      await press('Status  Open');
      await press('In progress');
      expect((await ticket())['status'], 'in-progress');
      await tester.enterText(find.byKey(const ValueKey('reply')), 'Nous regardons le fichier');
      await press('Send reply');
      final replies = (await ticket())['replies'] as List;
      expect([for (final r in replies) r['internal']], [true, false]);
      await open('/support', {'id': data.consentCase});
      for (final read in ['School summary', 'Structure counts', 'Setup progress']) {
        await press(read);
        await settle(tester);
        debugPrint('read $read');
        expect(find.textContaining('refused'), findsNothing);
        expect(find.textContaining('This is not allowed now'), findsNothing);
      }
      Future<Json> grant() => row(() => admin.listSupportGrants({'limit': 100}), data.grant);
      final approved = await grant();
      expect(approved['status'], 'approved');
      await expectLater(
        admin.readSupport(command({'grantId': data.waitingGrant, 'action': 'school.summary'})),
        forbidden,
      );
      // A second support operator cannot use this operator's consent.
      final colleague = 'colleague-${newRequestId()}@edaya.test';
      final other = PlatformClient(transport(await ask(() => signIn(colleague))));
      await ask(
        () => admin.create(
          command({
            'email': colleague,
            'permissions': ['PLATFORM_SUPPORT_READ', 'PLATFORM_SUPPORT_ACCESS'],
          }),
        ),
      );
      expect((await ask(other.me)).permissions, contains('PLATFORM_SUPPORT_ACCESS'));
      await expectLater(
        other.readSupport(command({'grantId': data.grant, 'action': 'school.summary'})),
        forbidden,
      );
      await expectLater(
        observer.decideSupportGrant(
          command({'id': data.grant, 'revision': approved['revision'], 'decision': 'revoke'}),
        ),
        forbidden,
      );
      expect(await grant(), approved);
      await open('/support/access', {'id': data.grant});
      if (find.text('End this access').evaluate().isEmpty) {
        debugPrint('grants path ${tester.element(find.byType(Scaffold).first).nav.location}');
      }
      await press('End this access');
      await press('Cancel');
      expect(await grant(), approved);
      await press('End this access');
      await submit('End access');
      expect((await grant())['status'], 'revoked');
      await expectLater(
        admin.readSupport(command({'grantId': data.grant, 'action': 'school.summary'})),
        forbidden,
      );
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets(
    '[admin.actions] school, integration, settings and operator changes reach the server',
    (tester) async {
      final data = Seeded();
      await tester.runAsync(data.fill);
      final admin = data.admin;
      await enter(tester);

      final actions = _Actions(tester);
      final ask = actions.ask;
      final row = actions.row;
      final open = actions.open;
      final press = actions.press;
      final submit = actions.submit;
      final observer = PlatformClient(transport(await ask(() => signIn(Seeded.reader))));
      final forbidden = throwsA(isA<ApiError>().having((e) => e.status, 'status', 403));
      final conflict = throwsA(isA<ApiError>().having((e) => e.status, 'status', 409));

      // Organizations.
      await open('/organizations', {'id': data.organization});
      await press('Edit');
      await type(tester, 'phone', '+225 07 00 00 00 00');
      await submit('Save');
      expect(
        (await row(() => admin.listOrganizations({'limit': 100}), data.organization))['phone'],
        isNotNull,
      );

      // Schools.
      Future<Json> school() => row(
        () async => {
          'items': (await admin.listSchools({'limit': 100})).items,
        },
        data.school,
      );
      await open('/schools', {'id': data.school});
      final active = await school();
      await press('Suspend access');
      await type(tester, 'reason', 'Review first');
      await press('Cancel');
      await press('Discard');
      expect(await school(), active);
      await press('Suspend access');
      await type(tester, 'reason', 'Requested by the owner');
      await submit('Suspend access');
      expect((await school())['policy']['active'], isFalse);
      // Suspension ends every consent for the school.
      final waiting = await row(() => admin.listSupportGrants({'limit': 100}), data.waitingGrant);
      expect(waiting['status'], 'revoked');
      await press('Restore access');
      await type(tester, 'reason', 'Verified');
      await submit('Restore access');
      expect((await school())['policy']['active'], isTrue);
      await press('Change organization');
      await press('No organization');
      await wait(tester, find.textContaining('Réseau'));
      await tap(tester, find.textContaining('Réseau').first);
      await type(tester, 'reason', 'Joined a group');
      await submit('Save organization');
      expect((await school())['policy']['organizationId'], isNotNull);

      // Integrations.
      final key = await row(() => admin.listIntegrations({'limit': 100}), data.integration);
      await open('/integrations', {'id': data.integration});
      await press('Edit access');
      await type(tester, 'reason', 'Yearly review');
      await submit('Save access');
      await press('Rotate key');
      await type(tester, 'reason', 'Yearly rotation');
      await submit('Rotate and show key');
      await press('I saved the key');
      final rotated = await row(() => admin.listIntegrations({'limit': 100}), data.integration);
      expect(rotated['keyPrefix'], isNot(key['keyPrefix']));
      await press('Revoke');
      await type(tester, 'reason', 'Replaced');
      await submit('Revoke integration');
      expect(
        (await row(() => admin.listIntegrations({'limit': 100}), data.integration))['revokedAt'],
        isNotNull,
      );

      // Settings, put back afterwards.
      for (final days in ['12', '10']) {
        await open('/settings');
        await tap(tester, find.widgetWithText(TextButton, 'Edit').at(1));
        await type(tester, 'creationInvitationTtlDays', days);
        await type(tester, 'reason', 'Rural schools');
        await submit('Save');
        final settings = await ask(() => admin.getSettings({}));
        expect((settings as Json).toString(), contains('creationInvitationTtlDays: $days'));
      }

      // Leave the shared reader untouched even if this journey fails halfway.
      final email = 'operator-${newRequestId()}@edaya.test';
      final readerApi = PlatformClient(transport(await ask(() => signIn(email))));
      final reader = await ask(
        () => admin.create(
          command({
            'email': email,
            'permissions': ['PLATFORM_SUPPORT_READ', 'PLATFORM_SCHOOL_READ'],
          }),
        ),
      );
      await open('/operators', {'id': reader.id});
      await press('Edit access');
      await type(tester, 'reason', 'Support only');
      await tap(tester, find.text('View schools'));
      await submit('Save access');
      await expectLater(
        admin.updateOperator(
          command({
            'id': reader.id,
            'revision': reader.revision,
            'active': true,
            'permissions': ['PLATFORM_SUPPORT_READ', 'PLATFORM_SCHOOL_READ'],
            'reason': 'Stale access change',
          }),
        ),
        conflict,
      );
      expect((await ask(readerApi.me)).permissions, ['PLATFORM_SUPPORT_READ']);
      await expectLater(readerApi.listSchools({'limit': 1}), forbidden);
      expect((await ask(() => observer.listSchools({'limit': 1}))).items, hasLength(1));
      await press('Edit access');
      await type(tester, 'reason', 'Restore directory access');
      await tap(tester, find.text('View schools'));
      await submit('Save access');
      expect(
        (await ask(readerApi.me)).permissions,
        unorderedEquals(['PLATFORM_SUPPORT_READ', 'PLATFORM_SCHOOL_READ']),
      );
      expect((await ask(() => readerApi.listSchools({'limit': 1}))).items, hasLength(1));
      await press('Edit access');
      await type(tester, 'reason', 'On leave');
      await tap(tester, find.byKey(const ValueKey('field-active')));
      await submit('Save access');
      expect((await row(admin.list, reader.id))['isActive'], isFalse);
      await press('Edit access');
      await type(tester, 'reason', 'Back');
      await tap(tester, find.byKey(const ValueKey('field-active')));
      await submit('Save access');
      expect((await row(admin.list, reader.id))['isActive'], isTrue);
      await open('/operators', {'new': '1'});
      await type(tester, 'email', 'nobody@edaya.test');
      await tap(tester, find.text('View schools'));
      await press('Add operator', kind: FilledButton);
      await wait(tester, find.textContaining('No EDAYA account uses this email'));
      await tap(tester, find.byTooltip('Close'));
      await press('Discard');

      // The audit trail filters by the person, not by the operator record.
      final me = (await ask(admin.list)).firstWhere((r) => r['email'] == adminEmail);
      await open('/operators', {'id': me['id'] as String});
      await wait(tester, find.textContaining('Another operator must make changes'));
      expect(find.text('Edit access'), findsNothing);
      await expectLater(
        admin.updateOperator(
          command({
            'id': me['id'],
            'revision': me['revision'],
            'active': false,
            'permissions': me['permissions'],
            'reason': 'Self edit refused',
          }),
        ),
        conflict,
      );
      expect(await row(admin.list, me['id'] as String), me);
      await press('What they changed');
      expect(find.text('Nothing matches'), findsNothing);
      expect(find.text('Changed operator access'), findsWidgets);
      expect(find.text(adminEmail), findsWidgets);

      // Account lookup.
      Future<void> look(String email) async {
        await open('/accounts');
        await tester.enterText(find.byType(TextField).first, email);
        await press('Look up');
        await settle(tester);
      }

      await look('unknown@edaya.test');
      expect(find.text('No account uses this email'), findsOneWidget);
      await look(Seeded.customer);
      expect(find.text('Signed-in devices'), findsOneWidget);
      await press('Sign out everywhere');
      await type(tester, 'reason', 'Lost phone');
      await submit('Sign out everywhere');
      expect(find.textContaining('Signed out everywhere'), findsWidgets);
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets(
    '[admin.records] new records and a real conflict',
    (tester) async {
      final data = Seeded();
      await tester.runAsync(data.fill);
      final admin = data.admin;
      await enter(tester);
      Future<void> open(String path, Map<String, String?> query) async {
        tester.element(find.byType(Scaffold).first).nav.open(path, query);
        await settle(tester);
        await idle(tester);
      }

      Future<void> press(Finder target) async {
        await wait(tester, target);
        await tap(tester, target.last);
        await settle(tester, 20);
        await idle(tester);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('refused this request'), findsNothing);
      }

      Future<List<Json>> found(Future<Object?> Function() list) async =>
          (((await tester.runAsync(list))! as Map)['items'] as List).cast<Json>();

      final tag = newRequestId().substring(0, 8);
      await open('/organizations', {'new': '1'});
      await type(tester, 'name', 'Groupe $tag');
      await press(find.widgetWithText(FilledButton, 'Add organization'));
      Future<Json> created() async =>
          (await found(() => admin.listOrganizations({'search': 'Groupe $tag'}))).single;
      final createdId = (await created())['id'] as String;
      await open('/organizations', {'id': createdId});
      for (final archived in [true, false]) {
        await press(find.text('Edit'));
        await press(find.byKey(const ValueKey('field-archived')));
        await press(find.widgetWithText(FilledButton, 'Save'));
        expect((await created())['archived'], archived);
      }

      await open('/support', {'new': '1', 'for': data.school});
      await type(tester, 'subject', 'Question $tag');
      await type(tester, 'description', 'Une question');
      await press(find.widgetWithText(FilledButton, 'Open the case'));
      final made = await found(() => admin.listSupportCases({'search': 'Question $tag'}));
      expect(made.single['schoolId'], data.school);

      await open('/support', {'id': made.single['id'] as String});
      await press(find.text('Request access'));
      await press(find.widgetWithText(FilledButton, 'Ask the owner'));
      expect(find.textContaining('Waiting for the owner until'), findsOneWidget);

      await open('/integrations', {'new': '1', 'for': data.school});
      await type(tester, 'client', 'sync-$tag');
      await press(find.text('Students: read'));
      await press(find.widgetWithText(FilledButton, 'Create and show key'));
      await press(find.text('I saved the key'));
      final keys = await found(() => admin.listIntegrations({'schoolId': data.school}));
      expect(keys.where((k) => k['clientId'] == 'sync-$tag'), hasLength(1));

      // Someone else saves first: the server's own conflict code is understood.
      await open('/organizations', {'id': data.organization});
      await press(find.text('Edit'));
      await tester.runAsync(
        () => admin.saveOrganization(
          command({
            'id': data.organization,
            'revision': 1,
            'organization': {
              'name': 'Renamed $tag',
              'email': null,
              'phone': null,
              'address': null,
              'archived': false,
            },
          }),
        ),
      );
      await type(tester, 'name', 'Mine $tag');
      await press(find.widgetWithText(FilledButton, 'Save'));
      expect(find.textContaining('Someone else changed this'), findsOneWidget);
      expect(find.text('Mine $tag'), findsOneWidget);
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets('[admin.denied] someone who is not an operator is turned away', (tester) async {
    await tester.runAsync(() => signIn(Seeded.customer));
    await enter(tester, email: Seeded.customer);
    debugPrint('turned away: ${words(tester)}');
    expect(find.text('Overview'), findsNothing);
    expect(tester.takeException(), isNull);
  }, skip: skipReason != null);

  testWidgets('[admin.reader] a reader sees only what they may', (tester) async {
    await tester.runAsync(() async => AuthClient(baseUrl: api));
    await enter(tester, email: Seeded.reader);
    expect(find.text('Support cases'), findsWidgets);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Integrations'), findsNothing);
  }, skip: skipReason != null);
}
