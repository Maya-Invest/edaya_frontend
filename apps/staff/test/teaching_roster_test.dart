import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/class_teaching/teaching_roster_controller.dart';
import 'package:edaya_staff/features/students/subject_selection_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'class_teaching_test.dart';

const path = '$teachingPath/a/students';

class RosterFixture extends TeachingFixture {
  RosterFixture({bool manage = true}) {
    if (manage) extraGrants.add('ENROLLMENT_MANAGE');
    responses['/core/entities/subjects/list'] = (_) async => [
      {
        'id': 'math',
        'schoolId': 'one',
        'gradeLevelId': 'level',
        'academicYearId': 'y',
        'name': 'Mathématiques',
        'isOptional': true,
      },
    ];
    const student = {
      'id': 'st',
      'firstName': 'Ada',
      'lastName': 'Zulu',
      'schoolId': 'one',
    };
    const placement = {
      'id': 'e',
      'studentId': 'st',
      'classGroupId': 'g',
      'academicYearId': 'y',
      'status': 'active',
    };
    responses['/core/queries/get-class-subject-roster'] = (r) async {
      final body = jsonDecode(r.body);
      queries.add(body);
      return {
        'classSubjectId': body['classSubjectId'],
        'basis': unavailable ? 'unavailable' : 'current_selection',
        'students': [student],
      };
    };
    responses['/core/entities/enrollments/list'] = (_) async => [
      placement,
      {...placement, 'studentId': 's', 'endedAt': '2025-01-01T00:00:00Z'},
    ];
    responses['/core/entities/students/list'] = (_) async => [
      student,
      {...student, 'id': 's', 'firstName': 'Expired'},
    ];
    responses['/core/queries/get-student-subject-enrollments'] = (_) async => {
      'studentId': 'st',
      'schoolId': 'one',
      'placements': [placement],
      'offerings': [
        for (final id in ['a', 'b'])
          {
            'id': id,
            'name': 'Option $id',
            'classGroupId': 'g',
            'isOptional': true,
            'isOffered': true,
            'participationRevision': 5,
          },
      ],
      'enrollments': [],
      'periods': [],
    };
    responses['/core/commands/manage-student-subject-enrollments'] = (r) async {
      writes.add(jsonDecode(r.body));
      return {};
    };
  }
  final queries = <Json>[], writes = <Json>[];
  bool unavailable = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('school midnight honors daylight saving', () {
    expect(
      rosterMidnight(DateTime(2026, 7, 1), 'America/Toronto'),
      DateTime.utc(2026, 7, 1, 4),
    );
    expect(
      rosterMidnight(DateTime(2026, 1, 1), 'America/Toronto'),
      DateTime.utc(2026, 1, 1, 5),
    );
  });
  testWidgets(
    'rosterAt reloads historical day without showing unavailable names',
    (tester) async {
      final f = RosterFixture();
      await f.open(tester, '$path?q=test', width: 360);
      expect(find.text('Zulu Ada'), findsOneWidget);
      final roster = tester
          .element(find.text('Zulu Ada'))
          .levit
          .find<TeachingRosterController>();
      f.unavailable = true;
      roster.selectDate(DateTime(2026, 10, 2));
      await tester.pumpAndSettle();
      expect(f.queries.last, {
        'classSubjectId': 'a',
        'at': '2026-10-02T00:00:00.000Z',
      });
      expect(find.text('Zulu Ada'), findsNothing);
      expect(find.textContaining('Historique indisponible'), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets('blocked roster modal cannot query student placements', (
    tester,
  ) async {
    final f = RosterFixture(manage: false);
    await f.open(tester, '$path?modal=subject-roster');
    expect(f.paths.any((p) => p.endsWith('/enrollments/list')), isFalse);
    expect(find.text('Accès refusé.'), findsOneWidget);
    await f.close(tester);
  });
  testWidgets(
    'roster offers only current classmates and edits only this offering',
    (tester) async {
      final f = RosterFixture();
      await f.open(tester, '$path?modal=subject-roster');
      final roster = tester
          .element(find.text('Zulu Ada'))
          .levit
          .find<TeachingRosterController>();
      roster.choose(null);
      expect(roster.selectedStudents.single['id'], 'st');
      roster.proceed();
      await tester.pumpAndSettle();
      expect(find.text('Option b'), findsNothing);
      final edit = tester
          .element(find.text('Option a'))
          .levit
          .find<SubjectSelectionController>();
      edit.choose('a', const SubjectChoice('annual'));
      await edit.save();
      await tester.pumpAndSettle();
      expect(f.writes.single['expectedRevisions'], {'a': 5});
      expect(f.writes.single['operations'], [
        {
          'studentClassEnrollmentId': 'e',
          'classSubjectId': 'a',
          'selection': {'scope': 'annual'},
        },
      ]);
      expect(f.queries, isNotEmpty);
      await f.close(tester);
    },
  );
}
