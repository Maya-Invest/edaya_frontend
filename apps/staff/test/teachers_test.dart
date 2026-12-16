import 'package:edaya_staff/features/teachers/hub/teacher_assignment_hub_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_assignments_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_quick_login_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_availability_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_documents_controller.dart';
import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_toolbar.dart';
import 'package:edaya_staff/features/teachers/teachers_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_editor_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_profile_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_annual_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';
import 'staff_test.dart' show Fixture;

const path = '/school/teachers';
const teacher = {
  'id': 'w',
  'schoolId': 'one',
  'firstName': 'Maya',
  'lastName': 'Aka',
  'email': 'teacher@example.test',
  'identifier': 'ID-64',
  'isActive': true,
};

class TeacherFixture extends Fixture {
  TeacherFixture({
    bool manage = true,
    bool access = false,
    bool timetable = false,
  }) {
    extraGrants.add('STAFF_READ');
    if (manage) extraGrants.add('STAFF_MANAGE');
    if (access) {
      extraGrants.addAll(['ACCESS_CONTROL_MANAGE', 'ACCESS_CONTROL_READ']);
    }
    if (timetable) extraGrants.add('TIMETABLE_READ');
    responses['/core/directory/teachers'] = (r) async {
      filters.add(r.url.queryParameters);
      return {
        'teachers': [teacher],
        'total': 1,
        'assignmentCounts': {'w': 4},
      };
    };
    responses['/core/entities/teachers/list'] = (_) async => [teacher];
    responses['/core/entities/teachers/w'] = (_) async => teacher;
    responses['/core/entities/account-invitations/list'] = (_) async => [];
    responses['/core/queries/get-invitation-phone-options'] = (_) async => {
      'email': true,
      'methods': ['sms'],
    };
    responses['/core/entities/teacher-academic-year-profiles/list'] =
        (_) async => [if (annual != null) annual];
    responses['/core/entities/academic-disciplines/list'] = (_) async => [
      {'id': 'math', 'schoolId': 'one', 'name': 'Maths', 'isActive': true},
      {'id': 'old', 'schoolId': 'one', 'name': 'Retired', 'isActive': false},
    ];
    responses['/core/entities/teacher-assignments/list'] = (_) async => [];
    responses['/core/entities/teacher-unavailabilities/list'] = (_) async => [];

    const ctx = {'schoolId': 'one', 'academicYearId': 'y'};
    responses['/core/entities/class-groups/list'] = (_) async => [
      {...ctx, 'id': 'g', 'name': '6e'},
    ];
    responses['/core/entities/subjects/list'] = (_) async => [
      {...ctx, 'id': 'math', 'name': 'Maths'},
      {...ctx, 'id': 'sci', 'name': 'Sciences'},
    ];
    responses['/core/entities/class-subjects/list'] = (_) async => [
      {'id': 'm', 'classGroupId': 'g', 'subjectId': 'math'},
      {'id': 's', 'classGroupId': 'g', 'subjectId': 'sci'},
    ];
    const template = {
      'templateKey': 'teacher-timetable.v1',
      'titles': {'fr': 'Planning'},
    };
    responses['/core/queries/list-document-templates'] = (_) async => [
      template,
    ];
    responses['/core/queries/list-document-issuances'] = (_) async => [
      for (final status in ['ready', 'failed', 'other'])
        {
          'academicYearId': 'y',
          ...template,
          'id': status,
          'sourceId': status == 'other' ? 'unknown' : 'w',
          'status': status,
        },
    ];
    for (final key in [
      'assign-teacher',
      'remove-teacher-assignment',
      'request-document-issuance',
      'retry-document-issuance',
      'void-document-issuance',
      'register-teacher',
      'update-teacher-profile',
      'update-teacher-status',
      'remove-teacher',
      'upsert-teacher-academic-year-profile',
      'remove-teacher-academic-year-profile',
      'send-account-invitation',
    ]) {
      responses['/core/commands/$key'] = (r) async {
        final body = jsonDecode(r.body) as Json;
        commands.add((key, body));
        if (reject) throw StateError('test refusal');
        if (key == 'register-teacher') {
          responses['/core/entities/teachers/${body['id']}'] = (_) async => {
            ...teacher,
            ...body,
          };
        }
        if (key == 'upsert-teacher-academic-year-profile') {
          annual = {'id': 'an', 'schoolId': 'one', ...body};
        }
        if (key == 'remove-teacher-academic-year-profile') annual = null;
        return {...teacher, ...body};
      };
    }
  }
  Json? annual;
  final filters = <Map<String, String>>[];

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

  testWidgets('teacher filters, assignments, optional fields and permissions', (
    tester,
  ) async {
    final f = TeacherFixture(manage: false);
    await f.open(
      tester,
      '$path?q=Maya&sort=assignments&sortDir=desc&status=active&modal=create',
    );
    final c = tester
        .element(find.byType(DirectoryToolbar))
        .levit
        .find<TeachersController>();
    expect(c.creating, false);
    expect(c.data!.records.single['assignments'], 4);
    expect(c.query.fields, {
      'q': 'Maya',
      'sort': 'assignments',
      'sortDir': 'desc',
      'status': 'active',
    });
    expect(c.defaultColumns, {'assignments', 'status'});
    expect(f.paths.any((path) => path.contains('academic-disciplines')), false);
    c.toggleColumn('declaredDisciplines');
    await tester.pumpAndSettle();
    expect(f.paths.any((path) => path.contains('academic-disciplines')), true);
    c.toggleColumn('declaredDisciplines');
    await tester.pumpAndSettle();
    await f.close(tester);
  });
  testWidgets(
    'create validates names, preserves a request ID and blocks duplicate submits',
    (tester) async {
      final f = TeacherFixture(access: true);
      await f.open(tester, '$path?modal=create');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<TeacherEditorController>();
      await c.submit('en');
      expect(c.errors, containsAll(['firstName', 'lastName']));
      c.fields['firstName']!.text = 'Maya';
      c.fields['lastName']!.text = 'Aka';
      c.fields['email']!.text = 'not-valid';
      c.fields['identifier']!.text = '-ID';
      await c.submit('en');
      expect(c.errors, containsAll(['email', 'identifier']));
      c.fields['email']!.text = 'example@edaya.test';
      c.fields['identifier']!.text = 'QA-ID';
      await Future.wait([c.submit('en'), c.submit('en')]);
      await tester.pumpAndSettle();
      expect(f.commands.map((e) => e.$1), [
        'register-teacher',
        'send-account-invitation',
      ]);
      expect(f.commands.first.$2['requestId'], f.commands.first.$2['id']);
      expect(f.commands.last.$2['targetId'], f.commands.first.$2['id']);
      await f.close(tester);
    },
  );
  testWidgets(
    'profile preserves filters in default-tab redirect and skips inaccessible commands',
    (tester) async {
      final f = TeacherFixture(manage: false);
      await f.open(tester, '$path/w?q=Maya&modal=delete');
      final c = tester
          .element(foreground(find.text('Maya Aka')).first)
          .levit
          .find<TeacherProfileController>();
      expect(c.tab, 'profile');
      expect(c.page.query.fields, {'q': 'Maya'});
      expect(c.action, isNull);
      expect(c.tabs, ['profile', 'assignments', 'availability']);
      await c.toggleStatus();
      expect(f.commands, isEmpty);
      expect(f.paths.any((p) => p.contains('account-invitations')), false);
      await f.close(tester);
    },
  );
  testWidgets(
    'teacher identity update trims contact, preserves source and rechecks status',
    (tester) async {
      final f = TeacherFixture(access: true);
      await f.open(tester, '$path/w/profile?modal=edit-profile');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<TeacherEditorController>();
      c.fields['sourceFullName']!.text = 'M. Aka ';
      c.fields['phone']!.text = ' 123 ';
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(f.commands.single.$2, containsPair('sourceFullName', 'M. Aka '));
      expect(f.commands.single.$2, containsPair('phone', '123'));
      final profile = tester
          .element(foreground(find.text('Maya Aka')).first)
          .levit
          .find<TeacherProfileController>();
      await profile.toggleStatus();
      await tester.pumpAndSettle();
      expect(f.commands.last.$2, {'teacherId': 'w', 'isActive': false});
      await f.close(tester);
    },
  );
  testWidgets(
    'annual choices, custom period and hours validate before one academic year write',
    (tester) async {
      final f = TeacherFixture(access: true);
      await f.open(tester, '$path/w/profile?modal=edit-annual-profile');
      final c = tester
          .element(find.text('Maths').first)
          .levit
          .find<TeacherAnnualController>();
      expect(c.data!.labels, {'math': 'Maths'});
      c.hours.text = '-1';
      c.submit();
      expect(c.invalid, true);
      c.hours.text = '2,5';
      c.choose('other');
      c.submit();
      expect(c.invalid, true);
      c.label.text = 'Sprint';
      c.toggle('math');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(f.commands.single.$2, {
        'teacherId': 'w',
        'academicYearId': 'y',
        'disciplineIds': ['math'],
        'declaredHours': 2.5,
        'hoursPeriod': 'other',
        'hoursPeriodLabel': 'Sprint',
      });
      await f.close(tester);
    },
  );
  for (final target in [
    '?modal=create',
    '/w/profile',
    '/w/profile?modal=edit-annual-profile',
  ]) {
    testWidgets('teacher compact 200% type $target', (tester) async {
      final f = TeacherFixture(access: true, timetable: true);
      await f.open(tester, '$path$target', width: 320);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    });
  }

  testWidgets(
    'school access management is required even with staff management',
    (tester) async {
      final f = TeacherFixture();
      await f.open(tester, '$path/w/profile?modal=edit-profile');
      final c = tester
          .element(foreground(find.text('Maya Aka')).first)
          .levit
          .find<TeacherProfileController>();
      expect(c.action, isNull);
      await c.photoSaved('ignored');
      await c.toggleStatus();
      expect(f.commands, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'linked quick login checks options, expiry and single issue, portrait saves only path',
    (tester) async {
      final f = TeacherFixture(access: true);
      final sent = <Json>[];
      f.responses['/core/entities/teachers/w'] = (_) async => {
        ...teacher,
        'subjectId': 'linked',
      };
      f.responses['/core/teachers/w/quick-login-code'] = (r) async {
        if (r.method == 'POST') {
          sent.add(jsonDecode(r.body) as Json);
          return {'status': 'active'};
        }
        return {
          'contacts': [
            {'id': 'mail', 'hint': 'A…', 'channel': 'email'},
          ],
          'expiries': {'week': 1, 'none': null},
          'active': null,
        };
      };
      await f.open(tester, '$path/w/profile');
      final c = tester
          .element(find.text('Connexion rapide'))
          .levit
          .find<TeacherQuickLoginController>();
      expect(c.canIssue, false);
      expect(sent, isEmpty);
      c.toggle();
      c.period('year');
      c.choose('unknown');
      expect(c.expiry, 'week');
      c.period('none');
      expect(c.canIssue, true);
      await Future.wait([c.issue(), c.issue()]);
      await tester.pumpAndSettle();
      expect(sent.single, containsPair('identifierId', 'mail'));
      expect(sent.single, containsPair('expiry', 'none'));
      expect(c.canReveal, false);
      expect(c.notice, 'active');
      await c.profile.photoSaved('portrait');
      await tester.pumpAndSettle();
      expect(f.commands.single.$2, {'teacherId': 'w', 'photoUrl': 'portrait'});
      await f.close(tester);
    },
  );
  testWidgets(
    'teacher weekly and one-off constraints are exclusive and overlap the year',
    (tester) async {
      final f = TeacherFixture(access: true);
      await f.open(tester, '$path/w/availability?modal=add-unavailability');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<RuleEditorController>();
      expect(c.payload('en'), containsPair('dayOfWeek', 'monday'));
      c.fields['endTime']!.text = '07:59';
      expect(c.payload('en'), isNull);
      expect(c.issue, RuleIssue.times);
      c.fields['endTime']!.text = '14:00';
      c.fields['from']!.text = '2028-01-01';
      c.fields['until']!.text = '2028-02-01';
      expect(c.payload('en'), isNull);
      expect(c.issue, RuleIssue.outside);
      c.recurrence(false);
      c.fields['firstDate']!.text = '2027-03-01';
      c.fields['lastDate']!.text = '2027-03-01';
      c.fields['reason']!.text = ' Personal ';
      final rule = c.payload('en')!;
      expect(rule['reason'], 'Personal');
      expect(rule['startsAt'], '2027-03-01T08:00:00.000Z');
      for (final k in [
        'dayOfWeek',
        'startTime',
        'endTime',
        'effectiveFrom',
        'effectiveUntil',
      ]) {
        expect(rule[k], isNull);
      }
      await f.close(tester);
    },
  );
  testWidgets('teacher documents without timetable access issue no queries', (
    tester,
  ) async {
    final f = TeacherFixture(access: true);
    await f.open(tester, '$path/w/documents?modal=generate-document');
    expect(f.paths.where((p) => p.contains('document')), isEmpty);
    await f.close(tester);
  });
  test(
    'document transfer location is restricted to same-origin Rust storage',
    () {
      const origin = 'https://example.test';
      const ok = '$origin/core/files/memory/document';
      expect(TeacherDocumentsController.location(ok, origin).toString(), ok);
      for (final invalid in [
        'https://other.test/core/files/memory/doc',
        '$origin/api/doc',
        'https://a@example.test/core/files/memory/doc',
      ]) {
        expect(
          () => TeacherDocumentsController.location(invalid, origin),
          throwsFormatException,
        );
      }
    },
  );

  testWidgets(
    'partial multi-subject writes retain IDs and retry only unfinished assignments',
    (tester) async {
      final f = TeacherFixture(access: true);
      f.responses['/core/commands/assign-teacher'] = (r) async {
        final row = jsonDecode(r.body) as Json;
        f.commands.add(('assign', row));
        if (f.commands.length == 2) {
          throw StateError('synthetic second subject unavailable');
        }
        return row;
      };
      await f.open(tester, '$path/w/assignments?modal=form');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<AssignmentEditorController>();
      expect(c.payloads('en'), isEmpty);
      c.select('g');
      c.toggle('m');
      c.toggle('s');
      c.setEnded(true);
      expect(c.payloads('en'), isEmpty);
      expect(c.issue, AssignmentIssue.ended);
      c.starts.text = '2026-11-01';
      c.ends.text = '2026-10-01';
      expect(c.payloads('en'), isEmpty);
      expect(c.issue, AssignmentIssue.dates);
      c.ends.text = '2027-01-01';
      c.submit('en');
      c.submit('en');
      await tester.pumpAndSettle();
      expect(c.saved, {'m'});
      expect(c.locked, true);
      expect(f.commands.length, 2);
      expect(f.commands.first.$2['classSubjectId'], 'm');
      expect(c.payloads('en').single, f.commands.last.$2);
      c.submit('en');
      await tester.pumpAndSettle();
      expect(f.commands.length, 3);
      expect(f.commands[2].$2, f.commands[1].$2);
      await f.close(tester);
    },
  );
  const oldAssignment = {
    'id': 'other',
    'teacherId': 'w',
    'academicYearId': 'y',
    'kind': 'subject',
    'classSubjectId': 'm',
    'status': 'active',
    'startsAt': '2026-10-17T12:30:45.000Z',
  };
  testWidgets(
    'assignment edit preserves existing instant, single subject and homeroom target',
    (tester) async {
      final f = TeacherFixture(access: true);
      f.responses['/core/entities/teacher-assignments/list'] = (_) async => [
        oldAssignment,
      ];
      await f.open(tester, '$path/w/assignments?modal=form&modalTarget=other');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<AssignmentEditorController>();
      expect(c.group, 'g');
      expect(c.dirty, false);
      c.toggle('s');
      expect(c.subjects, {'s'});
      expect(c.payloads('en').single['startsAt'], oldAssignment['startsAt']);
      c.setKind(true);
      expect(c.payloads('en').single, containsPair('classSubjectId', null));
      await f.close(tester);
    },
  );
  testWidgets('assignment collision and stale delete never write', (
    tester,
  ) async {
    final f = TeacherFixture(access: true);
    f.responses['/core/entities/teacher-assignments/list'] = (_) async => [
      oldAssignment,
    ];
    await f.open(tester, '$path/w/assignments?modal=form');
    final c = tester
        .element(featureFields.first)
        .levit
        .find<AssignmentEditorController>();
    c.select('g');
    c.toggle('m');
    c.submit('en');
    expect(c.issue, AssignmentIssue.duplicate);
    expect(f.commands, isEmpty);
    await f.close(tester);
    final other = TeacherFixture(access: true);
    other.responses['/core/entities/teacher-assignments/list'] = (_) async => [
      {...oldAssignment, 'teacherId': 'another'},
    ];
    await other.open(
      tester,
      '$path/w/assignments?modal=delete-assignment&modalTarget=other',
    );
    expect(find.text('Retirer'), findsNothing);
    expect(other.commands, isEmpty);
    await other.close(tester);
  });
  testWidgets(
    'teacher document generated once, retries only owned failed documents',
    (tester) async {
      final f = TeacherFixture(timetable: true);
      await f.open(tester, '$path/w/documents?modal=generate-document');
      final c = tester
          .element(find.text('Générer le PDF'))
          .levit
          .find<TeacherDocumentsController>();
      expect(c.data!.history.length, 2);
      final issued = c.data!.history.first;
      expect(c.owns({...issued, 'schoolId': 'another'}), false);
      expect(c.owns({...issued, 'templateKey': 'class-timetable.v1'}), false);
      expect(c.owns({...issued, 'academicYearId': 'older'}), false);
      expect(c.canVoid(c.data!.history.first), false);
      c.submit('fr');
      c.submit('fr');
      await tester.pumpAndSettle();
      expect(f.commands.single.$1, 'request-document-issuance');
      expect(f.commands.single.$2['sourceId'], 'w');
      expect(f.commands.single.$2['locale'], 'fr');
      final list = tester
          .element(find.text('Télécharger le PDF'))
          .levit
          .find<TeacherDocumentsController>();
      await list.run(list.data!.history.last);
      await tester.pumpAndSettle();
      expect(f.commands.last.$1, 'retry-document-issuance');
      expect(f.commands.last.$2['issuanceId'], 'failed');
      await f.close(tester);
    },
  );
  testWidgets('document void needs scoped target and reason', (tester) async {
    final f = TeacherFixture(timetable: true)..extraGrants.add('DOCUMENT_VOID');
    await f.open(
      tester,
      '$path/w/documents?modal=void-document&modalTarget=ready',
    );
    final c = tester
        .element(find.text('Confirmer l’annulation'))
        .levit
        .find<TeacherDocumentsController>();
    c.submit('en');
    expect(c.invalid, true);
    expect(f.commands, isEmpty);
    c.reason.text = ' Replaced ';
    c.submit('en');
    await tester.pumpAndSettle();
    expect(f.commands.single.$1, 'void-document-issuance');
    expect(f.commands.single.$2['reason'], 'Replaced');
    await f.close(tester);
  });

  testWidgets(
    'legacy hub keeps safe trimmed filters and active current appointments only',
    (tester) async {
      final f = TeacherFixture(access: true)
        ..extraGrants.add('SCHOOL_STRUCTURE_READ');
      f.responses['/core/entities/teacher-assignments/list'] = (_) async => [
        oldAssignment,
        {...oldAssignment, 'id': 'ended', 'status': 'ended'},
        {...oldAssignment, 'id': 'foreign', 'academicYearId': 'other'},
      ];
      await f.open(
        tester,
        '/school/teacher-assignments?q=%20Maya%20&teacher=w&class=g&modal=create&debug=1',
      );
      final c = tester
          .element(foreground(find.text('Maya Aka')).last)
          .levit
          .find<TeacherAssignmentHubController>();
      expect(c.formRouter.address.path, hubPath);
      expect(c.formRouter.address.queryParameters, {
        'teacher': 'w',
        'class': 'g',
        'q': 'Maya',
      });
      expect(foreground(find.text('Maya Aka')), findsOneWidget);
      expect(c.results['w']!.single['id'], 'other');
      expect(c.editor, false);
      expect(f.commands, isEmpty);
      c.search.text = 'Science';
      c.apply();
      await tester.pumpAndSettle();
      expect(c.results, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'hub creation requires a selected authorized teacher and scoped offering',
    (tester) async {
      final f = TeacherFixture(access: true)
        ..extraGrants.add('SCHOOL_STRUCTURE_READ');
      await f.open(tester, '$hubPath?modal=create', width: 320);
      final c = tester
          .element(featureFields.first)
          .levit
          .find<AssignmentEditorController>();
      c.select('g');
      c.toggle('m');
      c.chooseTeacher('bogus');
      c.submit('en');
      expect(c.issue, AssignmentIssue.target);
      expect(f.commands, isEmpty);
      c.chooseTeacher('w');
      c.submit('en');
      await tester.pumpAndSettle();
      expect(f.commands.single.$2, containsPair('teacherId', 'w'));
      expect(f.commands.single.$2, containsPair('classSubjectId', 'm'));
      await f.close(tester);
    },
  );
  testWidgets(
    'hub removal is named, targeted and read-only links cannot mutate',
    (tester) async {
      final f = TeacherFixture(access: true)
        ..extraGrants.add('SCHOOL_STRUCTURE_READ');
      f.responses['/core/entities/teacher-assignments/list'] = (_) async => [
        oldAssignment,
      ];
      await f.open(
        tester,
        '$hubPath?modal=delete-assignment&modalTarget=other',
      );
      expect(find.textContaining('Maya Aka · 6e'), findsOneWidget);
      expect(f.commands, isEmpty);
      await tester.tap(find.text('Retirer'));
      await tester.pumpAndSettle();
      expect(f.commands.single.$2, {'teacherAssignmentId': 'other'});
      await f.close(tester);
      final read = TeacherFixture()..extraGrants.add('SCHOOL_STRUCTURE_READ');
      await read.open(tester, '$hubPath?modal=create');
      expect(find.text('Nouvelle affectation'), findsNothing);
      expect(read.commands, isEmpty);
      await read.close(tester);
    },
  );
}
