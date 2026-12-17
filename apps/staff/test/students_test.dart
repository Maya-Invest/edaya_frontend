import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/students/student_registration_controller.dart';
import 'package:edaya_staff/features/students/students_controller.dart';
import 'package:edaya_staff/features/students/subject_selection_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/router/directory_query.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

class StudentFixture extends Fixture {
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  final registrations = <Json>[];
  final enrollments = <Json>[];
  bool failEnrollment = false, failSubjects = false;
  bool mixed = false;
  StudentFixture() {
    extraGrants.addAll(['CLASS_READ', 'STUDENT_CREATE', 'ENROLLMENT_MANAGE']);
    const classes = [
      {
        'id': 'class',
        'name': 'Class A',
        'schoolId': 'one',
        'academicYearId': 'y',
      },
    ];
    responses['/core/queries/get-staff-shell-supplement'] = (_) async => {
      'classes': classes,
      'counts': {'schoolId': 'one', 'studentCount': 2},
    };
    responses['/core/entities/class-groups/list'] = (_) async => classes;
    directory = (params) async => {
      'rows': [
        for (final id in ['s', 'b'])
          {
            'id': id,
            'firstName': id,
            'lastName': 'Bamba',
            'status': 'active',
            'classId': mixed && id == 'b' ? 'other' : 'class',
            'enrollmentId': 'enr-$id',
            'attendance': 85,
          },
      ],
      'total': 2,
    };
    responses['/core/commands/register-student'] = (r) async {
      registrations.add(jsonDecode(r.body));
      return {};
    };
    responses['/core/commands/enroll-student'] = (r) async {
      enrollments.add(jsonDecode(r.body));
      if (failEnrollment) throw StateError('simulated enrollment failure');
      return {};
    };
    responses['/core/queries/get-student-subject-enrollments'] = (r) async {
      final id = jsonDecode(r.body)['studentId'];
      return {
        'studentId': id,
        'schoolId': 'one',
        'placements': [
          {
            'id': 'enr-$id',
            'academicYearId': 'y',
            'classGroupId': 'class',
            'status': 'active',
          },
        ],
        'periods': [
          {
            'id': 'p',
            'name': 'First',
            'startDate': '2019-01-01',
            'endDate': '2019-02-01',
            'academicYearId': 'y',
          },
          {
            'id': 'q',
            'name': 'Second',
            'startDate': '2099-01-01',
            'endDate': '2099-02-01',
            'academicYearId': 'y',
          },
        ],
        'offerings': [
          {
            'id': 'subject',
            'classGroupId': 'class',
            'name': 'Optional French',
            'isOptional': true,
            'isOffered': true,
            'participationRevision': 3,
          },
          {
            'id': 'required',
            'classGroupId': 'class',
            'name': 'Required',
            'isOptional': false,
            'isOffered': true,
            'participationRevision': 3,
          },
        ],
        'enrollments': [
          if (id == 's')
            {
              'studentClassEnrollmentId': 'enr-s',
              'classSubjectId': 'subject',
              'scope': 'periods',
              'periods': [
                {'periodId': 'p'},
              ],
            },
        ],
      };
    };
    responses['/core/commands/manage-student-subject-enrollments'] = (r) async {
      writes.add(jsonDecode(r.body));
      if (failSubjects) throw StateError('simulated lost response');
      return {};
    };
  }
  Future<StudentsController> mount(
    WidgetTester tester, {
    String query = '?view=list',
    String path = '/school/students',
    bool phone = false,
  }) async {
    if (phone) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) => configureStaff(
          scope,
          createAuth: auth,
          initialLocation: '$path$query',
        ),
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
    return tester
        .element(find.byType(DirectoryList, skipOffstage: false))
        .levit
        .find<StudentsController>();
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
  testWidgets(
    'guardian return preserves student selection, viewport and focus',
    (tester) async {
      final f = StudentFixture();
      f.directory = (_) async => {
        'total': 16,
        'rows': [
          for (var i = 0; i < 16; i++)
            {
              'id': i == 7 ? 's' : 's$i',
              'firstName': 'Student $i',
              'lastName': 'Bamba',
              'classId': 'class',
              'status': 'active',
            },
        ],
      };
      final c = await f.mount(
        tester,
        query: '?q=Bamba&sort=name&sortDir=desc&view=list&cardColumns=1',
      );
      final row = c.data!.records[7];
      await tester.pumpAndSettle();
      final target = find.byTooltip('Actions pour Student 7 Bamba');
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      final offset = Scrollable.of(tester.element(target)).position.pixels;
      expect(offset, greaterThan(0));
      c.open(row);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Awa Bamba'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Awa Bamba'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();
      expect(c.query.fields['sortDir'], 'desc');
      expect(c.query.fields['q'], 'Bamba');
      expect(
        Scrollable.of(tester.element(target)).position.pixels,
        closeTo(offset, 1),
      );
      expect(c.rowAnchor('s')!.hasFocus, isTrue);
      c.select(true);
      c.toggleRow(row);
      await tester.pumpAndSettle();
      c.open(row);
      await tester.pumpAndSettle();
      c.closeProfile();
      await tester.pumpAndSettle();
      expect(c.selection, {'s'});
      await f.close(tester);
    },
  );

  test('student view options do not leak into the Rust query', () {
    final query = DirectoryQuery(Destination.students, {
      'view': 'cards',
      'cardColumns': '4',
      'status': 'graduated',
      'photoReview': 'pending',
      'class': 'A',
      'sort': 'attendance',
    });
    expect(query.fields['view'], 'list');
    expect(query.fields['cardColumns'], '4');
    expect(query.request(0), {
      'status': 'graduated',
      'photoReview': 'pending',
      'classGroupId': 'A',
      'sort': 'attendance',
      'offset': 0,
      'limit': 40,
    });
  });
  testWidgets(
    'registration validates, retries only enrollment and opens profile',
    (tester) async {
      final f = StudentFixture()..failEnrollment = true;
      final c = await f.mount(tester, query: '?modal=create');
      final e = tester
          .element(find.byType(FilledButton).last)
          .levit
          .find<StudentRegistrationController>();
      await e.save('fr');
      expect(e.errors, contains('firstName'));
      e.fields['firstName']!.text = 'Aya';
      e.fields['lastName']!.text = 'Bamba';
      e.fields['identifier']!.text = '-invalid';
      e.fields['birthdate']!.text = '31/02/2017';
      await e.save('fr');
      expect(e.errors, containsAll(['identifier', 'birthdate']));
      e.fields['identifier']!.text = 'AB-1';
      e.fields['birthdate']!.text = '30/01/2017';
      await e.save('fr');
      await tester.pumpAndSettle();
      expect(e.registered, isTrue);
      expect(f.registrations.single['birthDate'], '2017-01-30T00:00:00.000Z');
      expect(f.registrations.single['id'], f.registrations.single['requestId']);
      f.failEnrollment = false;
      await e.save('fr');
      await tester.pumpAndSettle();
      expect(f.registrations.length, 1);
      expect(f.enrollments[0], f.enrollments[1]);
      expect(f.enrollments.last['classGroupId'], 'class');
      expect(c.shell.router.address.path, '/school/students/${e.id}/profile');
      await f.close(tester);
    },
  );
  testWidgets('registration unavailable without STUDENT_CREATE', (
    tester,
  ) async {
    final f = StudentFixture()..extraGrants.clear();
    final c = await f.mount(tester, query: '?modal=create');
    expect(c.creating, isFalse);
    expect(f.paths.contains('/core/entities/class-groups/list'), isFalse);
    await f.close(tester);
  });
  testWidgets(
    'mixed class selection cannot update subjects and filter resets selection',
    (tester) async {
      final f = StudentFixture()..mixed = true;
      final c = await f.mount(tester, phone: true);
      c.select(true);
      c.toggleVisible();
      expect(c.selectedClass, isNull);
      c.chooseSubjects();
      expect(c.subjectSelection, isFalse);
      c.toggle('status', 'active');
      await tester.pumpAndSettle();
      expect(c.selection, isNull);
      await f.close(tester);
    },
  );
  testWidgets(
    'period assignments preserve completed periods per student and replay request',
    (tester) async {
      final f = StudentFixture()..failSubjects = true;
      final c = await f.mount(tester);
      c.select(true);
      c.toggleVisible();
      c.chooseSubjects();
      await tester.pumpAndSettle();
      expect(find.text('Optional French'), findsOneWidget);
      expect(find.text('Required'), findsNothing);
      final e = tester
          .element(find.text('Optional French'))
          .levit
          .find<SubjectSelectionController>();
      expect(e.common('subject'), isNull);
      e.togglePeriod('subject', 'p');
      expect(e.operations, isEmpty);
      e.togglePeriod('subject', 'q');
      expect(e.operations.first['selection']['periodIds'], ['p', 'q']);
      expect(e.operations.last['selection']['periodIds'], ['q']);
      await e.save();
      expect(e.issue, SubjectIssue.failed);
      f.failSubjects = false;
      await e.save();
      await tester.pumpAndSettle();
      expect(f.writes.length, 2);
      expect(f.writes[0], f.writes[1]);
      expect(f.writes.last['expectedRevisions'], {'subject': 3});
      expect(c.selection, isNull);
      await f.close(tester);
    },
  );
}
