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

/// Every change an operator can make, through the pages, then read back from
/// the server.
void main() {
  testWidgets(
    '[admin.actions] every action reaches the server',
    (tester) async {
      final data = Seeded();
      await tester.runAsync(data.fill);
      final admin = data.admin;
      await enter(tester);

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

      // Organizations.
      await open('/organizations', {'id': data.organization});
      await press('Edit');
      await type(tester, 'phone', '+225 07 00 00 00 00');
      await submit('Save');
      expect(
        (await row(() => admin.listOrganizations({'limit': 100}), data.organization))['phone'],
        isNotNull,
      );

      // Invitations.
      await open('/invitations');
      await press('Invite by email');
      final guest = 'guest-${newRequestId().substring(0, 8)}@edaya.test';
      await type(tester, 'email', guest);
      await submit('Send invitation');
      Future<Json> invitation() async =>
          ((await ask(() => admin.listCreationInvitations({'search': guest, 'limit': 5})))['items']
                      as List)
                  .single
              as Json;
      await open('/invitations', {'id': (await invitation())['id'] as String});
      await press('Send again');
      await submit('Send again');
      expect((await invitation())['deliveryVersion'], 2);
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
      final observer = PlatformClient(transport(await ask(() => signIn(Seeded.reader))));
      final forbidden = throwsA(isA<ApiError>().having((e) => e.status, 'status', 403));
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
      await submit('End access');
      expect((await grant())['status'], 'revoked');
      await expectLater(
        admin.readSupport(command({'grantId': data.grant, 'action': 'school.summary'})),
        forbidden,
      );

      // Schools.
      Future<Json> school() => row(
        () async => {
          'items': (await admin.listSchools({'limit': 100})).items,
        },
        data.school,
      );
      await open('/schools', {'id': data.school});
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
      expect(await found(() => admin.listOrganizations({'search': 'Groupe $tag'})), hasLength(1));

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
