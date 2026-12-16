import 'support/feature_fields.dart';
import 'dart:convert';
import 'package:edaya_staff/features/students/profile/annual_profile_controller.dart';
import 'package:edaya_staff/features/students/subject_selection_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/features/students/profile/student_editor_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'students_test.dart' show StudentFixture;

class StudentProfileFixture extends StudentFixture {
  final commands = <String, Json>{};
  StudentProfileFixture() {
    responses['/core/entities/student-academic-year-profiles/list'] =
        (_) async => [
          {
            'schoolId': 'one',
            'studentId': 's',
            'academicYearId': 'y',
            'id': 'annual',
            'placementStatusId': 'placed',
            'isRepeating': false,
          },
        ];
    responses['/core/entities/placement-statuses/list'] = (_) async => [
      {'schoolId': 'one', 'id': 'placed', 'name': 'Enrolled'},
    ];
    for (final cmd in [
      'upsert-student-academic-year-profile',
      'remove-student-academic-year-profile',
    ]) {
      responses['/core/commands/$cmd'] = (r) async {
        commands[cmd] = jsonDecode(r.body);
        return {};
      };
    }
    extraGrants.addAll([
      'ENROLLMENT_READ',
      'STUDENT_MANAGE',
      'PARENT_MANAGE',
      'STUDENT_HEALTH_READ',
      'STUDENT_HEALTH_UPDATE',
      'STUDENT_NOTE_READ',
      'STUDENT_NOTE_MANAGE',
    ]);
    for (final cmd in [
      'update-student-profile',
      'update-student-status',
      'create-student-note',
      'update-student-note',
      'correct-human-identifier',
      'upsert-student-health-profile',
      'review-student-photo',
      'publish-student-photo',
      'update-guardian-student-link',
      'link-guardian-to-student',
      'transfer-student',
    ]) {
      responses['/core/commands/$cmd'] = (r) async {
        commands[cmd] = jsonDecode(r.body);
        return {};
      };
    }
    responses['/core/entities/student-health-profiles/list'] = (_) async => [];
    responses['/core/entities/student-photo-submissions/list'] = (_) async =>
        [];
    responses['/core/queries/get-student-notes-with-authors'] = (_) async => {
      'notes': [
        {
          'id': 'n',
          'studentId': 's',
          'title': 'Trial',
          'body': 'Read',
          'category': 'work',
          'visibility': 'staff',
        },
      ],
      'authors': [],
    };
    responses['/core/queries/get-student-placement-history'] = (_) async => {
      'classes': [
        {'id': 'class', 'schoolId': 'one', 'name': 'Class A'},
      ],
      'enrollments': [
        {
          'id': 'enr-s',
          'studentId': 's',
          'classGroupId': 'class',
          'academicYearId': 'y',
          'status': 'active',
        },
      ],
    };
    responses['/core/entities/class-groups/list'] = (_) async => [
      {
        'id': 'other',
        'name': 'Class B',
        'academicYearId': 'y',
        'schoolId': 'one',
      },
    ];
    responses['/core/entities/class-subjects/list'] = (_) async => [];
    responses['/core/directory/guardians'] = (_) async => {
      'guardiansRaw': [
        {'id': 'new', 'firstName': 'Parent', 'schoolId': 'one'},
      ],
      'total': 1,
    };
  }
}

StudentEditorController editor(WidgetTester t) =>
    t.element(find.text('Enregistrer')).levit.find<StudentEditorController>();

void main() {
  testWidgets('annual information is separate from participation and grants', (
    tester,
  ) async {
    final f = StudentProfileFixture()..extraGrants.clear();
    await f.mount(tester, query: '/s/enrollments?modal=edit-annual-profile');
    expect(find.textContaining('Enrolled'), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
    expect(
      f.paths.any(
        (p) =>
            p.contains('placement-history') ||
            p.contains('student-subject-enrollments'),
      ),
      false,
    );
    await f.close(tester);
  });
  testWidgets(
    'year details use selected student and year, independent history and scoped removal',
    (tester) async {
      final f = StudentProfileFixture();
      await f.mount(
        tester,
        query: '/s/enrollments?modal=edit-annual-profile',
        phone: true,
      );
      final a = tester
          .element(find.text('Enregistrer'))
          .levit
          .find<AnnualProfileController>();
      a.setRepeating(true);
      await a.save();
      await tester.pumpAndSettle();
      expect(f.commands['upsert-student-academic-year-profile'], {
        'studentId': 's',
        'academicYearId': 'y',
        'placementStatusId': 'placed',
        'isRepeating': true,
      });
      expect(find.textContaining('Optional French'), findsOneWidget);
      expect(find.textContaining('Class A'), findsOneWidget);
      final p = tester
          .element(find.textContaining('Optional French'))
          .levit
          .find<StudentProfileController>();
      p.open('remove-annual-profile');
      await tester.pumpAndSettle();
      final b = tester
          .element(foreground(find.text('Supprimer')))
          .levit
          .find<AnnualProfileController>();
      await b.save();
      await tester.pumpAndSettle();
      expect(f.commands['remove-student-academic-year-profile'], {
        'id': 'annual',
      });
      expect(tester.takeException(), isNull);
      await f.close(tester);
    },
  );
  testWidgets(
    'individual optional subjects preserve class revisions and return to year tab',
    (tester) async {
      final f = StudentProfileFixture();
      final directory = await f.mount(
        tester,
        query: '/s/enrollments?modal=subject-selection&modalTarget=class',
      );
      final c = tester
          .element(find.text('Enregistrer'))
          .levit
          .find<SubjectSelectionController>();
      expect(c.students.single['enrollmentId'], 'enr-s');
      c.choose('subject', const SubjectChoice('annual'));
      await c.save();
      await tester.pumpAndSettle();
      expect(f.writes.single['expectedRevisions'], {'subject': 3});
      expect(
        directory.shell.router.address.path,
        '/school/students/s/enrollments',
      );
      expect(directory.shell.router.address.queryParameters, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'bare route retains action, rejects empty identity, edits and closes scope',
    (tester) async {
      final f = StudentProfileFixture();
      final d = await f.mount(
        tester,
        query: '/s?q=Aya&modal=edit-profile',
        phone: true,
      );
      expect(d.shell.router.address.path, '/school/students/s/profile');
      expect(d.query.fields['q'], 'Aya');
      final c = editor(tester);
      c.fields['firstName']!.clear();
      await c.save('en');
      expect(c.invalid('firstName'), true);
      c.fields['firstName']!.text = 'Updated';
      await c.save('en');
      await tester.pumpAndSettle();
      expect(f.commands['update-student-profile'], {
        'studentId': 's',
        'firstName': 'Updated',
        'lastName': 'Bamba',
      });
      expect(c.isClosed, true);
      expect(find.text('Awa Bamba'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    },
  );
  testWidgets('separate management grants and target records are required', (
    tester,
  ) async {
    final f = StudentProfileFixture()..extraGrants.clear();
    await f.mount(tester, query: '/s/profile?modal=edit-health');
    expect(find.text('Enregistrer'), findsNothing);
    expect(
      f.paths.any((p) => p.contains('health') || p.contains('note')),
      false,
    );
    final c = tester
        .element(find.text('Awa Bamba'))
        .levit
        .find<StudentProfileController>();
    c.open('link-guardian');
    await tester.pumpAndSettle();
    expect(find.text('Enregistrer'), findsNothing);
    expect(f.commands, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'health, guardian links, status, identifiers, notes and photos send scoped payloads',
    (tester) async {
      final f = StudentProfileFixture();
      await f.mount(tester, query: '/s/profile');
      final c = tester
          .element(find.text('Awa Bamba'))
          .levit
          .find<StudentProfileController>();
      Future<void> save(
        String key,
        void Function(StudentEditorController) change, {
        String? target,
      }) async {
        c.open(key, target: target);
        await tester.pumpAndSettle();
        final e = editor(tester);
        change(e);
        await e.save('en');
        await tester.pumpAndSettle();
        expect(e.isClosed, true, reason: key);
      }

      await save('change-status', (e) => e.choose('status', 'inactive'));
      await save(
        'correct-identifier',
        (e) => e.fields['identifier']!.text = 'next-id',
      );
      await save('edit-health', (e) => e.choose('bloodType', 'B+'));
      await save('note', (e) => e.fields['body']!.text = 'Read again');
      await save(
        'edit-note',
        (e) => e.choose('category', 'progress'),
        target: 'n',
      );
      await save('link-guardian', (e) => e.choose('guardianId', 'new'));
      await save(
        'guardian-relationship',
        (e) => e.choose('canPickup', true),
        target: 'g',
      );
      await c.photoSaved('/core/files/pic/content');
      await tester.pumpAndSettle();
      expect(f.commands['publish-student-photo']!['attachmentId'], 'pic');
      expect(f.commands['update-student-status']!['status'], 'inactive');
      expect(f.commands['correct-human-identifier']!['identifier'], 'NEXT-ID');
      expect(f.commands['upsert-student-health-profile']!['bloodType'], 'B+');
      expect(f.commands['create-student-note']!['body'], 'Read again');
      expect(f.commands['update-student-note']!['category'], 'progress');
      expect(f.commands['link-guardian-to-student']!['guardianId'], 'new');
      expect(f.commands['update-guardian-student-link']!['canPickup'], true);
      await f.close(tester);
    },
  );
  testWidgets(
    'class transfer requires acknowledgment for dropped optional subjects',
    (tester) async {
      final f = StudentProfileFixture();
      f.responses['/core/queries/get-student-subject-enrollments'] =
          (_) async => {
            'enrollments': [
              {
                'studentClassEnrollmentId': 'enr-s',
                'classSubjectId': 'choice',
                'scope': 'annual',
              },
            ],
            'offerings': [
              {
                'id': 'choice',
                'subjectId': 'lang',
                'name': 'Language',
                'isOptional': true,
              },
            ],
          };
      await f.mount(tester, query: '/s/profile?modal=change-class');
      final c = editor(tester);
      c.choose('classGroupId', 'other');
      await c.save('en');
      await tester.pumpAndSettle();
      expect(f.commands, isEmpty);
      expect(find.text('Language'), findsOneWidget);
      c.choose('acknowledge', true);
      await c.save('en');
      await tester.pumpAndSettle();
      expect(f.commands['transfer-student']!['acknowledgedDroppedSubjectIds'], [
        'lang',
      ]);
      await f.close(tester);
    },
  );
}
