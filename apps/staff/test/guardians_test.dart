import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_toolbar.dart';
import 'package:edaya_staff/common/profile/account_invitations_controller.dart';
import 'package:edaya_staff/features/guardians/guardian_editor_controller.dart';
import 'package:edaya_staff/features/guardians/guardian_profile_controller.dart';
import 'package:edaya_staff/features/guardians/guardian_relationship_controller.dart';
import 'package:edaya_staff/features/guardians/guardians_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';
import 'staff_test.dart' show Fixture;

const path = '/school/guardians';
const guardian = {
  'id': 'g',
  'schoolId': 'one',
  'firstName': 'Awa',
  'lastName': 'Bamba',
  'email': 'guardian@example.test',
  'phone': '+22512345678',
  'identifier': 'ID-92',
};
const student = {
  'id': 's',
  'schoolId': 'one',
  'firstName': 'Aya',
  'lastName': 'Bamba',
};
const link = {
  'id': 'l',
  'schoolId': 'one',
  'studentId': 's',
  'guardianId': 'g',
  'relationship': 'mother',
  'canPickup': true,
};

class GuardianFixture extends Fixture {
  GuardianFixture({
    bool manage = true,
    bool access = false,
    bool linked = false,
  }) {
    if (manage) extraGrants.add('PARENT_MANAGE');
    if (access) extraGrants.add('ACCESS_CONTROL_MANAGE');
    responses['/core/directory/guardians'] = (_) async => {
      'guardiansRaw': [guardian],
      'linksRaw': [link],
      'studentsRaw': [student],
      'total': 1,
    };
    responses['/core/queries/get-guardian-profile'] = (r) async => {
      'guardian': {...guardian, 'id': jsonDecode(r.body)['guardianId']},
      'links': [if (linked) link],
    };
    responses['/core/entities/students/list'] = (_) async => [student];
    responses['/core/entities/guardian-links/list'] = (_) async => [
      {...link, 'guardianId': 'other', 'emergencyContactPriority': 2},
    ];
    responses['/core/entities/account-invitations/list'] = (_) async => [];
    responses['/core/queries/get-invitation-phone-options'] = (_) async => {
      'email': true,
      'methods': ['sms'],
    };
    for (final key in [
      'register-guardian',
      'update-guardian-profile',
      'remove-guardian',
      'link-guardian-to-student',
      'update-guardian-student-link',
      'send-account-invitation',
    ]) {
      responses['/core/commands/$key'] = (r) async {
        final body = jsonDecode(r.body) as Json;
        commands.add((key, body));
        return body;
      };
    }
  }
  final commands = <(String, Json)>[];
  final lifecycle = LevitScopeLifecycleController();
  Future<void> open(
    WidgetTester tester,
    String location, {
    double width = 1280,
  }) async {
    tester.view.physicalSize = Size(width, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (width == 320) {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) =>
            configureStaff(scope, createAuth: auth, initialLocation: location),
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();

  testWidgets(
    'directory maps linked names, optional fields, selection and safe query',
    (tester) async {
      final fixture = GuardianFixture();
      await fixture.open(tester, '$path?q=Awa');
      final c = tester
          .element(find.byType(DirectoryToolbar))
          .levit
          .find<GuardiansController>();
      expect(find.text('Aya Bamba'), findsOneWidget);
      c.select(true);
      c.toggleVisible();
      await tester.pumpAndSettle();
      expect(c.selection, {'g'});
      expect(c.allVisible, isTrue);
      c.toggleRow(c.data!.records.single);
      expect(c.selection, isEmpty);
      c.select(false);
      c.toggleColumn('email');
      expect(
        c.fields(const StaffLabels('en')).map((f) => f.name),
        contains('Email'),
      );
      c.sort('phone');
      await tester.pumpAndSettle();
      expect(c.query.fields, {'q': 'Awa', 'sort': 'phone', 'sortDir': 'asc'});
      c.create();
      await tester.pumpAndSettle();
      expect(c.shell.router.address.queryParameters['modal'], 'create');
      expect(c.query.request(0).containsKey('modal'), isFalse);
      await fixture.close(tester);
    },
  );

  testWidgets(
    'create validates, guards unsaved changes and submits a single idempotent command',
    (tester) async {
      final fixture = GuardianFixture();
      await fixture.open(tester, '$path?q=Awa&modal=create', width: 320);
      final c = tester
          .element(featureFields.first)
          .levit
          .find<GuardianEditorController>();
      await c.submit();
      expect(c.errors, contains('lastName'));
      c.fields['lastName']!.text = ' Example ';
      c.fields['email']!.text = 'bad';
      await c.submit();
      expect(c.errors, contains('email'));
      c.fields['email']!.text = '';
      c.cancel();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Continuer la saisie'));
      await tester.pumpAndSettle();
      c.toggle('sendAccountInvitation');
      await Future.wait([c.submit(), c.submit()]);
      await tester.pumpAndSettle();
      final (operation, body) = fixture.commands.single;
      expect(operation, 'register-guardian');
      expect(body['id'], body['requestId']);
      expect(body['sendAccountInvitation'], false);
      expect(body['smsNotificationsEnabled'], isFalse);
      expect(body['lastName'], 'Example');
      expect(body['email'], isNull);
      expect(c.isClosed, isTrue);
      expect(find.text('ID-92'), findsOneWidget);
      await fixture.close(tester);
    },
  );

  testWidgets(
    'reader cannot enter edit, relationship, add or deletion via URL',
    (tester) async {
      final fixture = GuardianFixture(manage: false);
      await fixture.open(tester, '$path/g?modal=edit-profile', width: 320);
      final c = tester
          .element(find.text('ID-92'))
          .levit
          .find<GuardianProfileController>();
      expect(foreground(find.text('Awa Bamba')), findsOneWidget);
      expect(find.text('guardian@example.test'), findsOneWidget);
      expect(featureFields, findsNothing);
      for (final modal in ['create', 'guardian-relationship', 'delete']) {
        c.directory.shell.router.open(
          Uri.parse('$path/g?modal=$modal&modalTarget=g:new'),
        );
        await tester.pumpAndSettle();
        expect(featureFields, findsNothing);
        expect(find.text('ID-92'), findsOneWidget);
      }
      expect(fixture.commands, isEmpty);
      expect(fixture.paths.any((p) => p.contains('invitations')), isFalse);
      await fixture.close(tester);
    },
  );

  testWidgets(
    'edit preserves filters, updates preferences and confirms removal',
    (tester) async {
      final fixture = GuardianFixture();
      await fixture.open(tester, '$path/g?q=Awa&modal=edit-profile');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<GuardianEditorController>();
      final router = c.directory.shell.router;
      expect(find.textContaining('SMS'), findsNothing);
      c.toggle('hasAccess');
      c.fields['occupation']!.text = 'Test';
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(router.address.toString(), '$path/g?q=Awa');
      expect(
        c.profile!.data,
        isNotNull,
        reason: c.profile!.state.value.toString(),
      );
      expect(fixture.commands.single.$1, 'update-guardian-profile');
      expect(fixture.commands.single.$2['hasAccess'], false);
      expect(
        fixture.commands.single.$2,
        isNot(contains('smsNotificationsEnabled')),
      );
      expect(fixture.commands.single.$2['occupation'], 'Test');
      router.open(Uri.parse('$path/g?q=Awa&modal=delete'));
      await tester.pumpAndSettle();
      expect(fixture.commands, hasLength(1));
      expect(router.address.queryParameters['modal'], 'delete');
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(fixture.commands.last.$1, 'remove-guardian');
      expect(router.address.toString(), '$path?q=Awa');
      await fixture.close(tester);
    },
  );

  for (final linked in [false, true]) {
    testWidgets(
      'relationship checks occupied priority and saves existing = $linked',
      (tester) async {
        final fixture = GuardianFixture(linked: linked);
        await fixture.open(
          tester,
          '$path/g?modal=guardian-relationship&modalTarget=g:${linked ? 's' : 'new'}',
        );
        final c = tester
            .element(foreground(find.text('Awa Bamba')))
            .levit
            .find<GuardianRelationshipController>();
        if (!linked) await c.choose('s');
        await tester.pumpAndSettle();
        expect(c.taken, {2});
        c.change('emergencyContactPriority', 2);
        await c.submit();
        expect(fixture.commands, isEmpty);
        c.change('emergencyContactPriority', 1);
        c.change('notes', 'Note');
        await c.submit();
        await tester.pumpAndSettle();
        final (op, body) = fixture.commands.single;
        expect(
          op,
          linked ? 'update-guardian-student-link' : 'link-guardian-to-student',
        );
        expect(body['guardianId'], 'g');
        expect(body['studentId'], 's');
        expect(body['emergencyContactPriority'], 1);
        expect(body['canPickup'], linked);
        expect(body['notes'], 'Note');
        expect(c.isClosed, true);
        await fixture.close(tester);
      },
    );
  }
  testWidgets(
    'account invitations require a valid address and their own grant',
    (tester) async {
      final fixture = GuardianFixture(access: true, manage: false);
      await fixture.open(tester, '$path/g');
      final c = tester
          .element(find.text('Inviter'))
          .levit
          .find<AccountInvitationsController>();
      expect(c.methods, ['email']);
      c.open(InvitationAction.delivery);
      c.address.text = 'invalid';
      await c.submit('fr');
      expect(fixture.commands, isEmpty);
      c.address.text = 'valid@example.test';
      await c.submit('fr');
      await tester.pumpAndSettle();
      expect(fixture.commands.single.$1, 'send-account-invitation');
      expect(fixture.commands.single.$2['targetId'], 'g');
      await fixture.close(tester);
    },
  );
}
