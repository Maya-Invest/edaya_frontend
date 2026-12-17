import 'support/feature_fields.dart';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/assessments/assessment.dart';
import 'package:edaya_staff/features/assessments/assessment_detail_controller.dart';
import 'package:edaya_staff/features/assessments/assessment_editor_controller.dart';
import 'package:edaya_staff/features/assessments/assessments_page.dart';
import 'package:edaya_staff/features/assessments/grading_controller.dart';
import 'package:edaya_staff/features/assessments/marks_review.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'teachers_test.dart' show TeacherFixture;
import 'staff_test.dart' show Fixture;

const base = '/classes/g/evaluations';
const sheet = '/e/grading?task=grade-entry&taskTarget=e&taskPanel=entry';

class BookFixture extends Fixture {
  BookFixture() {
    extraGrants.addAll(['CLASS_READ', 'ASSESSMENT_READ', 'GRADE_READ']);
    const school = {'id': 'one'};
    const year = {
      'id': 'y',
      'schoolId': 'one',
      'name': '2026',
      'startDate': '2026-09-01',
      'endDate': '2027-06-01',
      'status': 'published',
    };
    const group = {
      'id': 'g',
      'schoolId': 'one',
      'academicYearId': 'y',
      'gradeLevelId': 'level',
      'name': 'Alpha',
    };
    responses['/core/queries/get-academic-context'] = (_) async => {
      'school': school,
      'years': [year],
      'periods': [
        if (older)
          {
            ...year,
            'id': 'old',
            'name': 'Previous',
            'academicYearId': 'y',
            'startDate': '2026-08-01',
            'endDate': '2026-08-30',
          },
        {
          ...year,
          'id': 'p',
          'name': 'Term',
          'academicYearId': 'y',
          'isLocked': locked,
        },
      ],
    };
    responses['/core/entities/class-groups/list'] = (_) async => [group];
    responses['/core/queries/get-assessment-editor-context'] = (_) async => {
      'classSubjectsRaw': [
        {
          'id': 'offer',
          'classGroupId': 'g',
          'subjectId': 'subject',
          'isOffered': true,
        },
      ],
      'subjectsRaw': [
        {...group, 'id': 'subject', 'name': 'History'},
      ],
      'assessmentsRaw': [
        assessment,
        {
          ...assessment,
          'id': 'x',
          'classGroupId': 'not-g',
          'title': 'Wrong class',
        },
      ],
      'markResults': [
        {'assessmentId': 'e', 'results': marks, 'rosterCount': 2},
      ],
      'classSize': 2,
    };
    responses['/core/queries/get-assessment-marks-review'] = (_) async {
      if (failReview && marks.isNotEmpty) throw ApiError(503, null);
      return snapshot;
    };
    responses['/core/commands/record-assessment-result'] = (r) async {
      final Json input = jsonDecode(r.body);
      writes.add(input);
      if (failSecond && input['studentId'] == 'b') throw ApiError(503, null);
      revision += jump ? 2 : 1;
      final value = {...input, 'revision': 1};
      marks.add(value);
      return value;
    };
    for (final action in [
      'request-assessment-marks-correction',
      'approve-assessment-marks-correction',
      'reject-assessment-marks-correction',
      'withdraw-assessment-marks-correction',
      'submit-assessment-marks',
      'update-assessment',
      'create-assessment',
      'remove-assessment',
      'complete-assessment',
    ]) {
      responses['/core/commands/$action'] = (r) async {
        writes.add(jsonDecode(r.body));
        return assessment;
      };
    }
  }
  int revision = 1;
  bool older = false;
  String title = 'Geometry', status = 'draft';
  bool failSecond = false, jump = false, failReview = false, locked = false;
  final marks = <Json>[], writes = <Json>[], corrections = <Json>[];
  Json get assessment => {
    'id': 'e',
    'periodId': older ? 'old' : 'p',
    'classGroupId': 'g',
    'classSubjectId': 'offer',
    'kind': 'quiz',
    'title': title,
    'maxScore': 20,
    'coefficient': 1,
    'marksRevision': revision,
    'marksStatus': status,
    'startsAt': '2026-10-01T08:00:00Z',
    'endsAt': '2026-10-01T09:00:00Z',
    'attachments': [],
  };
  Json get snapshot => {
    'assessment': assessment,
    'students': [
      for (final id in ['a', 'b'])
        {'id': id, 'firstName': 'Learner', 'lastName': id},
    ],
    'results': marks,
    'gradingPolicy': {'status': 'completed', 'revision': 3},
    'publishedResultIds': [],
    'allowedActions': {'submit': true, 'requestCorrection': true},
    'corrections': corrections,
  };
  final lifecycle = LevitScopeLifecycleController();
  late StaffRouter router;
  late WidgetTester tester;
  Future<void> start(WidgetTester t, String path, {bool write = true}) async {
    tester = t;
    if (write) {
      extraGrants.addAll([
        'GRADE_MANAGE',
        'ASSESSMENT_MANAGE',
        'GRADE_VALIDATE',
      ]);
    }
    await t.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (s) {
          configureStaff(
            s,
            createAuth: auth,
            initialLocation:
                path.startsWith('/') && path.startsWith('/classes/')
                ? path
                : '$base$path',
          );
          router = s.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await t.pumpAndSettle();
  }

  T controller<T extends Object>() => tester
      .element(
        find
            .descendant(
              of: find.byType(AssessmentsPage),
              matching: foreground(find.byType(Text)),
            )
            .last,
      )
      .levit
      .find<T>();
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  test('only distinct scale conversions need a second value', () {
    final review = MarksReview({});
    const raw = {'kind': 'numeric', 'value': 12, 'maximum': 20};
    expect(
      review.conversion({
        'originalEntry': raw,
        'calculation': {'value': 12.0, 'maximum': 20},
      }),
      isNull,
    );
    expect(
      review.conversion({
        'originalEntry': raw,
        'calculation': {'value': 60, 'maximum': 100},
      })?['value'],
      60,
    );
  });
  testWidgets(
    'teacher sees only active assignments and matching class and period',
    (t) async {
      final f = TeacherFixture();
      f.extraGrants.add('ASSESSMENT_READ');
      f.responses['/core/queries/get-academic-context'] =
          BookFixture().responses['/core/queries/get-academic-context']!;
      f.responses['/core/entities/teacher-assignments/list'] = (_) async => [
        for (final id in ['m', 's'])
          {
            'kind': 'subject',
            'status': id == 'm' ? 'active' : 'inactive',
            'classSubjectId': id,
            'teacherId': 'w',
            'academicYearId': 'y',
          },
      ];
      const record = {
        'classGroupId': 'g',
        'classSubjectId': 'm',
        'periodId': 'p',
        'kind': 'quiz',
        'title': 'Allowed',
        'id': 'r',
      };
      f.responses['/core/entities/assessments/list'] = (_) async => [
        record,
        {...record, 'periodId': 'other', 'title': 'Wrong term'},
        {...record, 'classSubjectId': 's', 'title': 'Inactive'},
        {...record, 'classGroupId': 'other', 'title': 'Other class'},
      ];
      await f.open(t, '/school/teachers/w/evaluations', width: 360);
      expect(find.text('Allowed'), findsOneWidget);
      for (final title in ['Wrong term', 'Inactive', 'Other class']) {
        expect(find.text(title), findsNothing);
      }
      await f.close(t);
    },
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('strict numbers and exceptional results', () {
    final r = MarksReview(BookFixture().snapshot);
    for (final score in ['', '-1', '1e1', '5,2.1', '21', 'NaN']) {
      expect(r.values((score: score, designation: 'scored')), isNull);
    }
    expect(r.values((score: '14,5', designation: 'scored'))?['score'], 14.5);
    expect(r.values((score: '17', designation: 'absent'))?['score'], isNull);
    final stats = MarkStatistics([
      {
        'score': 12,
        'calculation': {'policyRevision': 1, 'value': 15, 'maximum': 20},
      },
      {'score': 8},
    ], 20);
    expect(stats.updating, isTrue);
    expect(stats.average, isNull);
  });
  testWidgets(
    'homework aliases drop queries, bare ID retains filters, wrong class never shown',
    (t) async {
      final f = BookFixture();
      await f.start(t, '/classes/g/homework/e?modal=delete');
      expect(f.router.address.toString(), '$base/e/details');
      expect(find.text('Wrong class'), findsNothing);
      f.router.open(Uri.parse('$base/e?kind=quiz&r=1&r=2'));
      await t.pumpAndSettle();
      expect(f.router.address.toString(), '$base/e/details?kind=quiz&r=1&r=2');
      f.router.open(Uri.parse('/classes/g/homework?kind=other'));
      await t.pumpAndSettle();
      expect(f.router.address.toString(), base);
      await f.close();
    },
  );
  testWidgets(
    'legacy detail finds an older term without ignoring explicit selection',
    (t) async {
      final f = BookFixture()..older = true;
      await f.start(t, '/classes/g/homework/e');
      expect(f.controller<AssessmentDetailController>().item.id, 'e');
      f.router.open(Uri.parse('$base/e/details?periodId=p'));
      await t.pumpAndSettle();
      expect(find.text('Geometry'), findsNothing);
      await f.close();
    },
  );
  for (final creating in [true, false]) {
    testWidgets(
      creating
          ? 'homework has a civil deadline'
          : 'quiz edits preserve the school clock',
      (t) async {
        final f = BookFixture();
        await f.start(t, creating ? '?modal=create' : '/e/details?modal=edit');
        final c = f.controller<AssessmentEditorController>();
        if (creating) c.type('homework');
        c.title.text = 'History worksheet';
        c.day.text = '2026-10-02';
        c.change();
        expect(c.ready, isTrue);
        const contextPath = '/core/queries/get-assessment-editor-context';
        int reads() => f.paths.where((path) => path == contextPath).length;
        final before = reads();
        await c.save();
        await t.pumpAndSettle();
        // Edits also check the previous revision before writing.
        expect(reads() - before, creating ? 1 : 2);
        final body = f.writes.single;
        expect(body['classSubjectId'], 'offer');
        expect(body['dueAt'], creating ? '2026-10-02' : null);
        expect(body['startsAt'], creating ? null : '2026-10-02T08:00:00.000Z');
        await f.close();
      },
    );
  }
  testWidgets('submit requires explicit confirmation with both revisions', (
    t,
  ) async {
    final f = BookFixture();
    await f.start(t, '/e/grading?modal=submit-marks');
    expect(f.writes, isEmpty);
    await f.controller<GradeEntryController>().save();
    await t.pumpAndSettle();
    expect(f.writes.single['expectedRevision'], 1);
    expect(f.writes.single['expectedGradingRevision'], 3);
    await f.close();
  });
  testWidgets('keyboard advances and out-of-range scores block saving', (
    t,
  ) async {
    final f = BookFixture();
    await f.start(t, sheet);
    final c = f.controller<GradeEntryController>();
    c.fields('a').focus.requestFocus();
    await t.pumpAndSettle();
    t.testTextInput.enterText('21');
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pumpAndSettle();
    expect(c.fields('b').focus.hasFocus, isTrue);
    expect(c.ready, isFalse);
    expect(f.writes, isEmpty);
    await f.close();
  });
  testWidgets('read-only grants block direct entry', (t) async {
    final f = BookFixture();
    await f.start(t, sheet, write: false);
    expect(f.controller<GradeEntryController>().available, isFalse);
    expect(f.writes, isEmpty);
    await f.close();
  });
  testWidgets('stale edit refuses overwrite', (t) async {
    final f = BookFixture();
    await f.start(t, '/e/details?modal=edit');
    final editor = f.controller<AssessmentEditorController>();
    expect(editor.ready, isTrue);
    f.title = 'Someone else edited';
    await editor.save();
    expect(editor.error, 'stale');
    expect(f.writes, isEmpty);
    await f.close();
  });
  testWidgets('attachment-only edit preserves original timing', (t) async {
    final f = BookFixture();
    await f.start(t, '/e/details?modal=attach');
    final editor = f.controller<AssessmentEditorController>();
    editor.add();
    editor.files.single.name.text = 'Reference';
    editor.files.single.size.text = '1 MB';
    editor.change();
    await editor.save();
    await t.pumpAndSettle();
    expect(f.writes.single['startsAt'], f.assessment['startsAt']);
    expect(f.writes.single['attachments'].single['name'], 'Reference');
    await f.close();
  });
  for (final key in ['delete', 'complete']) {
    testWidgets('$key waits for confirmation', (t) async {
      final f = BookFixture();
      await f.start(t, '/e/details?modal=$key');
      expect(f.writes, isEmpty);
      await f.controller<AssessmentDetailController>().confirm();
      await t.pumpAndSettle();
      expect(f.writes.single['assessmentId'], 'e');
      await f.close();
    });
  }
  testWidgets('unauthorized and locked sheets stay read-only', (t) async {
    final f = BookFixture()..locked = true;
    await f.start(t, sheet);
    expect(f.controller<GradeEntryController>().available, isFalse);
    expect(f.writes, isEmpty);
    await f.close();
  });
  testWidgets(
    'second failure preserves drafts, request ID and confirmed first row',
    (t) async {
      final f = BookFixture()..failSecond = true;
      await f.start(t, sheet);
      final c = f.controller<GradeEntryController>();
      c.change('a', score: '11.5');
      c.change('b', designation: 'absent');
      await c.save();
      expect(c.saved, 1);
      expect(c.pending, ['b']);
      expect(c.issue, 'save');
      f.failSecond = false;
      await c.save();
      await t.pumpAndSettle();
      expect(f.writes.map((v) => v['studentId']), ['a', 'b', 'b']);
      expect(f.writes[1]['expectedRevision'], 2);
      expect(f.writes[2]['requestId'], f.writes[1]['requestId']);
      await f.close();
    },
  );
  testWidgets('revision jump halts entry before next student', (t) async {
    final f = BookFixture()..jump = true;
    await f.start(t, sheet);
    final c = f.controller<GradeEntryController>();
    c.change('a', score: '8');
    c.change('b', score: '9');
    await c.save();
    expect(c.halted, isTrue);
    expect(c.issue, 'stale');
    expect(f.writes, hasLength(1));
    await f.close();
  });
  testWidgets('verify a confirmed result after network loss before resuming', (
    t,
  ) async {
    final f = BookFixture()..failReview = true;
    await f.start(t, sheet);
    final c = f.controller<GradeEntryController>();
    c.change('a', score: '8');
    c.change('b', score: '9');
    await c.save();
    expect(c.issue, 'verify');
    f.failReview = false;
    await c.verify();
    expect(c.pending, ['b']);
    await c.save();
    await t.pumpAndSettle();
    expect(f.writes, hasLength(2));
    await f.close();
  });
  testWidgets('correction addresses one official mark and requires a reason', (
    t,
  ) async {
    final f = BookFixture()..status = 'submitted';
    f.marks.add({
      'id': 'rb',
      'studentId': 'b',
      'assessmentId': 'e',
      'score': 12,
      'designation': 'scored',
    });
    await f.start(t, '/e/grading?modal=correct-mark&modalTarget=rb');
    final c = f.controller<GradeEntryController>();
    c.change('b', score: '14');
    expect(c.ready, isFalse);
    c.explain('Recount');
    await c.save();
    await t.pumpAndSettle();
    expect(f.writes.single['changes'].single['resultId'], 'rb');
    expect(f.writes.single['expectedGradingRevision'], 3);
    await f.close();
  });
  for (final key in ['approve', 'reject', 'withdraw']) {
    testWidgets('$key checks target and version', (t) async {
      final f = BookFixture()..status = 'submitted';
      f.corrections.add({
        'id': 'fix',
        'version': 4,
        'status': 'pending',
        'authorSubjectId': 'mock',
        'reason': 'Review',
        'allowedActions': {key: true},
      });
      await f.start(t, '/e/grading?modal=$key-correction&modalTarget=fix');
      final c = f.controller<GradeEntryController>();
      if (key == 'reject') c.explain('Already reviewed');
      await c.save();
      await t.pumpAndSettle();
      expect(f.writes.single['expectedVersion'], 4);
      expect(f.writes.single['correctionId'], 'fix');
      await f.close();
    });
  }
}
