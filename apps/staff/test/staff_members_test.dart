import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_toolbar.dart';
import 'package:edaya_staff/features/staff/staff_controller.dart';
import 'package:edaya_staff/features/staff/staff_editor_controller.dart';
import 'package:edaya_staff/features/staff/staff_profile_controller.dart';
import 'package:edaya_staff/features/staff/staff_access.dart';
import 'package:edaya_staff/features/staff/staff_scope_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';
import 'staff_test.dart' show Fixture;

const path = '/school/staff';
const member = {
  'id': 'w',
  'schoolId': 'one',
  'firstName': 'Maya',
  'lastName': 'Aka',
  'email': 'staff@example.test',
  'phone': '+22512345678',
  'identifier': 'ID-64',
  'profileRole': 'accountant',
  'isActive': true,
  'accountKind': 'human',
};
const group = {
  'id': 'c',
  'schoolId': 'one',
  'name': 'Grade 1',
  'gradeLevelId': 'grade',
  'academicYearId': 'y',
};
const assignment = {
  'staffId': 'w',
  'classGroupId': 'c',
  'classSubjectId': 'offering',
  'responsibility': 'Teacher',
};
const projection = {
  'classGroups': [group],
  'groups': [group],
  'assignments': [assignment],
  'classSubjects': [
    {'id': 'offering', 'subjectId': 'subject'},
  ],
  'subjects': [
    {'id': 'subject', 'name': 'Maths'},
  ],
};

class StaffFixture extends Fixture {
  StaffFixture({bool manage = true, bool access = false, bool owner = false}) {
    extraGrants.add('STAFF_READ');
    if (manage) extraGrants.add('STAFF_MANAGE');
    if (access) {
      extraGrants.addAll(['ACCESS_CONTROL_MANAGE', 'ACCESS_CONTROL_READ']);
    }
    responses['/core/directory/staff'] = (_) async => {
      ...projection,
      'staff': [member],
      'total': 1,
    };
    responses['/core/queries/get-staff-profile'] = (r) async => {
      'profile': {
        ...projection,
        'staff': {
          ...member,
          'id': jsonDecode(r.body)['staffId'],
          if (owner) 'subjectId': 'me',
        },
        if (owner) 'ownerSubjectId': 'me',
      },
    };
    responses['/core/entities/account-invitations/list'] = (_) async => [];
    responses['/core/queries/get-invitation-phone-options'] = (_) async => {
      'email': true,
      'methods': ['sms'],
    };
    responses['/core/entities/staff-roles/list'] = (_) async => [
      {
        'id': 'job',
        'schoolId': 'one',
        'name': 'Librarian',
        'shortName': 'LIB',
        'isActive': true,
      },
      {
        'id': 'old',
        'schoolId': 'one',
        'name': 'Old',
        'shortName': 'OLD',
        'isActive': false,
      },
    ];
    responses['/core/entities/staff-permission-profiles/list'] = (_) async => [
      {
        'id': 'reader',
        'schoolId': 'one',
        'name': 'Reader',
        'permissions': ['STUDENT_READ'],
      },
    ];
    responses['/core/authorization/permission-catalog'] = (_) async => {
      'items': [
        {
          'permission': 'STUDENT_READ',
          'scopePolicy': {
            'mode': 'resources',
            'allowedKinds': ['student', 'class_group'],
          },
        },
      ],
    };
    responses['/core/entities/class-groups/list'] = (_) async => [group];
    for (final key in [
      'register-staff-member',
      'update-staff-member-profile',
      'update-staff-member-status',
      'remove-staff-member',
      'apply-staff-permission-profile',
    ]) {
      responses['/core/commands/$key'] = (r) async {
        final body = jsonDecode(r.body) as Json;
        commands.add((key, body));
        if (key == 'apply-staff-permission-profile' && reject) {
          throw StateError('test refusal');
        }
        if (key == 'update-staff-member-status' && reject) {
          return {'id': 'other'};
        }
        return {...member, ...body};
      };
    }
  }
  bool reject = false;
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

  test(
    'policy validates duplicate selections, mixed all and explicit scopes and required subject classes',
    () {
      final policy = ScopePolicy({'student', 'subject'}, true);
      const student = {'kind': 'student', 'studentId': 's'};
      const subject = {'kind': 'subject', 'gradeLevelId': 'grade'};
      expect(policy.valid([student]), true);
      expect(policy.valid([student, student]), false);
      expect(
        policy.valid([
          student,
          {'kind': 'all', 'grain': 'student'},
        ]),
        false,
      );
      expect(policy.valid([subject]), false);
      expect(
        policy.valid([
          {'kind': 'all', 'grain': 'subject'},
        ]),
        false,
      );
      expect(
        policy.valid([
          {...subject, 'classGroupId': 'class'},
        ]),
        true,
      );
    },
  );
  testWidgets(
    'staff list shows classes and staff role, search and scoped data',
    (tester) async {
      final fixture = StaffFixture();
      await fixture.open(tester, '$path?q=Aka');
      final c = tester
          .element(find.byType(DirectoryToolbar))
          .levit
          .find<StaffController>();
      expect(foreground(find.text('Grade 1')), findsOneWidget);
      expect(find.text('Comptable'), findsOneWidget);
      c.select(true);
      c.toggleVisible();
      expect(c.selection, {'w'});
      c.select(false);
      c.create();
      await tester.pumpAndSettle();
      expect(c.shell.router.address.queryParameters, {
        'q': 'Aka',
        'modal': 'create',
      });
      expect(fixture.paths.any((p) => p.contains('permission-catalog')), false);
      await fixture.close(tester);
    },
  );
  testWidgets(
    'create keeps registration across a failed assignment and retries only the profile',
    (tester) async {
      final fixture = StaffFixture(access: true)..reject = true;
      await fixture.open(tester, '$path?modal=create');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<StaffEditorController>();
      await c.submit();
      expect(c.errors, containsAll(['firstName', 'lastName']));
      c.fields['firstName']!.text = 'Maya';
      c.fields['lastName']!.text = 'Aka';
      expect(c.roles, ['Librarian']);
      expect(c.profiles.single.id, 'reader');
      c.assign('reader');
      c.toggleInvite();
      await tester.pumpAndSettle();
      final scope = tester
          .element(find.text('Classe'))
          .levit
          .find<StaffScopeController>();
      scope.edit('class_group');
      await tester.pumpAndSettle();
      scope.toggle('c');
      await tester.pumpAndSettle();
      expect(c.scopes.single['classGroupId'], 'c');
      await Future.wait([c.submit(), c.submit()]);
      expect(c.registered, isTrue);
      expect(c.failure, isNotNull);
      await tester.pumpAndSettle();
      expect(find.text('Classe · Grade 1'), findsOneWidget);
      final creation = fixture.commands.first.$2;
      expect(creation['id'], creation['requestId']);
      expect(creation['accountKind'], 'human');
      expect(creation['sendAccountInvitation'], false);
      expect(creation['profileRole'], 'Librarian');
      fixture.reject = false;
      await tester.ensureVisible(find.text('Réessayer l’attribution'));
      await tester.tap(find.text('Réessayer l’attribution'));
      await tester.pumpAndSettle();
      expect(fixture.commands.map((e) => e.$1), [
        'register-staff-member',
        'apply-staff-permission-profile',
        'apply-staff-permission-profile',
      ]);
      expect(fixture.commands.last.$2['academicYearId'], 'y');
      expect(fixture.commands.last.$2['staffId'], creation['id']);
      expect(c.isClosed, true);
      await fixture.close(tester);
    },
  );
  testWidgets(
    'profile changes preserve email, protected fields, status rollback and class info',
    (tester) async {
      final fixture = StaffFixture()..reject = true;
      await fixture.open(tester, '$path/w/profile?q=Maya');
      final c = tester
          .element(foreground(find.text('Maya Aka')))
          .levit
          .find<StaffProfileController>();
      expect(find.text('Maths'), findsOneWidget);
      expect(foreground(find.text('Grade 1')), findsOneWidget);
      await c.status(false);
      expect(c.data!['isActive'], true);
      expect(c.failure, isNotNull);
      fixture.reject = false;
      c.edit();
      await tester.pumpAndSettle();
      final edit = tester
          .element(featureFields.first)
          .levit
          .find<StaffEditorController>();
      expect(edit.role, 'accountant');
      edit.fields['phone']!.text = '+22522334455';
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      final body = fixture.commands.last.$2;
      expect(body['phone'], '+22522334455');
      expect(body['email'], 'staff@example.test');
      for (final key in [
        'profileRole',
        'accountKind',
        'serviceElevated',
        'subjectId',
        'isActive',
      ]) {
        expect(body.containsKey(key), false);
      }
      expect(c.page.shell.router.address.toString(), '$path/w/profile?q=Maya');
      c.remove();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(fixture.commands.last.$1, 'remove-staff-member');
      await fixture.close(tester);
    },
  );
  for (final manage in [false, true]) {
    testWidgets(
      'protected owner and restricted reader have no status or deletion, manager = $manage',
      (tester) async {
        final fixture = StaffFixture(manage: manage, owner: manage);
        await fixture.open(tester, '$path/w/profile?modal=delete', width: 320);
        final c = tester
            .element(foreground(find.text('Maya Aka')))
            .levit
            .find<StaffProfileController>();
        expect(c.canRemove, false);
        expect(c.canChangeStatus, false);
        expect(find.byType(Switch), findsNothing);
        await c.status(false);
        expect(fixture.commands, isEmpty);
        c.page.shell.router.open(Uri.parse('$path/w/permissions'));
        await tester.pumpAndSettle();
        expect(find.text('Accès refusé'), findsOneWidget);
        expect(fixture.paths.any((p) => p.contains('permission')), false);
        await fixture.close(tester);
      },
    );
  }
  testWidgets('200% editor handles scoped dismissal and preserves query', (
    tester,
  ) async {
    final fixture = StaffFixture();
    await fixture.open(
      tester,
      '/configuration/staff/w?q=Maya&modal=edit-profile',
      width: 320,
    );
    final c = tester
        .element(featureFields.first)
        .levit
        .find<StaffEditorController>();
    c.fields['firstName']!.text = 'Other';
    c.cancel();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(foreground(find.text('Maya Aka')), findsOneWidget);
    expect(fixture.commands, isEmpty);
    await fixture.close(tester);
  });
}
