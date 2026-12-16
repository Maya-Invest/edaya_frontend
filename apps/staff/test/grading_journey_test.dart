import 'support/feature_fields.dart';
import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/assessments/assessments_page.dart';
import 'package:edaya_staff/features/assessments/grading_controller.dart';
import 'package:edaya_staff/features/corrections/corrections_controller.dart';
import 'package:edaya_staff/features/corrections/corrections_page.dart';
import 'package:edaya_staff/features/report_cards/report_controller.dart';
import 'package:edaya_staff/features/students/grades/student_grades_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'assessments_test.dart' show BookFixture;
import 'report_cards_test.dart' show ReportsFixture, draft;

void main() {
  testWidgets(
    'J10 one pupil through submission, correction, report, publication and revised snapshot',
    (t) async {
      final f = ReportsFixture();
      f.extraGrants.addAll([
        'GRADE_READ',
        'GRADE_MANAGE',
        'GRADE_VALIDATE',
        'ASSESSMENT_READ',
      ]);
      final book = BookFixture();
      final assessment = {
        ...book.assessment,
        'classGroupId': 'class',
        'periodId': 'term',
      };
      final mark = <String, dynamic>{
        'id': 'res',
        'assessmentId': 'e',
        'studentId': 's',
        'score': 9,
        'designation': 'scored',
      };
      const pupil = {'id': 's', 'firstName': 'Aya', 'lastName': 'Bamba'};
      const comment = 'Reviewed term';
      final record = <String, dynamic>{
        'id': 'fix',
        'schoolId': 'one',
        'className': 'Class A',
        'teacherName': 'Teacher',
        'students': [
          {'id': 's', 'name': 'Aya Bamba'},
        ],
        'version': 2,
        'status': 'pending',
        'workflow': 'grades',
        'revisions': [],
        'consequences': [],
        'reason': 'Recount',
        'title': 'Recount',
        'createdAt': '2026-03-19T00:00:00Z',
      };
      final actions = <String>[];
      f.responses['/core/queries/get-assessment-editor-context'] = (_) async =>
          {
            'assessmentsRaw': [assessment],
            'subjectsRaw': [
              {
                'id': 'm',
                'schoolId': 'one',
                'academicYearId': 'y',
                'name': 'Maths',
              },
            ],
            'classSubjectsRaw': [
              {'id': 'offer', 'classGroupId': 'class', 'subjectId': 'm'},
            ],
            'markResults': [
              {
                'assessmentId': 'e',
                'rosterCount': 1,
                'results': [mark],
              },
            ],
          };
      f.responses['/core/queries/get-assessment-marks-review'] = (_) async => {
        ...book.snapshot,
        'assessment': assessment,
        'students': [pupil],
        'results': [mark],
      };
      f.responses['/core/queries/list-teacher-corrections'] = (_) async => {
        'items': [record],
        'total': 1,
        'filters': {'classes': [], 'students': [], 'teachers': []},
      };
      f.responses['/core/queries/get-teacher-correction'] = (_) async => {
        'context': record,
        'correction': record,
        'history': [],
        'allowedActions': {'approve': true},
        'original': {},
      };
      f.responses['/core/students/history/grades'] = (_) async => {
        'total': 1,
        'graded': 1,
        'average': mark['score'],
        'subjects': [
          {
            'subject': 'Maths',
            'average': mark['score'],
            'total': 1,
            'graded': 1,
          },
        ],
        'items': [
          {
            'id': 'res',
            'title': 'Geometry',
            'subject': 'Maths',
            'date': '2026-03-18',
            'score': mark['score'],
            'outOf': 20,
            'coefficient': 1,
            'classGroupId': 'class',
            'assessmentId': 'e',
          },
        ],
      };
      for (final key in [
        'submit-assessment-marks',
        'request-assessment-marks-correction',
        'approve-assessment-marks-correction',
        'generate-report-card-result',
        'write-homeroom-report-comment',
        'publish-report-card-result',
        'request-document-issuance',
      ]) {
        f.responses['/core/commands/$key'] = (r) async {
          final Json payload = jsonDecode(r.body);
          actions.add(key);
          try {
            switch (key) {
              case 'submit-assessment-marks':
                expectSync(
                  payload['expectedRevision'],
                  assessment['marksRevision'],
                );
                assessment['marksStatus'] = 'submitted';
              case 'request-assessment-marks-correction':
                final change = payload['changes'].single;
                expectSync(change['resultId'], 'res');
                record['changes'] = [
                  {
                    'studentId': 's',
                    'before': {...mark},
                    ...change,
                  },
                ];
              case 'approve-assessment-marks-correction':
                expectSync(payload['correctionId'], record['id']);
                expectSync(payload['expectedVersion'], record['version']);
                mark['score'] = record['changes'].single['proposed']['score'];
              case 'generate-report-card-result':
                expectSync(payload['studentId'], 's');
                expectSync(payload['periodId'], 'term');
                final next = {
                  ...draft,
                  'id': payload['id'],
                  'overallAverage': mark['score'],
                  'version': f.card['version'] + 1,
                };
                f.card = f.card['status'] == 'published'
                    ? {...f.card, 'revisedDraft': next}
                    : next;
              case 'write-homeroom-report-comment':
                expectSync(payload['expectedVersion'], f.card['version']);
                f.card = {
                  ...f.card,
                  'teacherComment': payload['teacherComment'],
                  'version': f.card['version'] + 1,
                };
              case 'publish-report-card-result':
                expectSync(payload['reviewedDraftVersion'], f.card['version']);
                expectSync(payload['reviewedGradingRevision'], 3);
                f.card = {
                  ...f.card,
                  'status': 'published',
                  'version': f.card['version'] + 1,
                };
              case 'request-document-issuance':
                expectSync(payload['sourceId'], f.card['id']);
                expectSync(payload['templateKey'], 'report-card.v1');
            }
          } catch (e) {
            actions.add(e.toString());
            rethrow;
          }
          return f.card;
        };
      }
      Future<void> visit(String path) async {
        f.router.open(Uri.parse(path));
        await t.pumpAndSettle();
      }

      T child<T extends Object>(Type type) => t
          .element(
            find
                .descendant(
                  of: find.byType(type),
                  matching: foreground(find.byType(Text)),
                )
                .last,
          )
          .levit
          .find<T>();
      const grades = '/classes/class/evaluations/e/grading?periodId=term';
      await f.start(t, '$grades&modal=submit-marks');
      await child<GradeEntryController>(AssessmentsPage).save();
      await t.pumpAndSettle();
      await visit('$grades&modal=correct-mark&modalTarget=res');
      final c = child<GradeEntryController>(AssessmentsPage);
      c.change('s', score: '13');
      c.explain('Recount');
      await c.save();
      await t.pumpAndSettle();
      await visit(
        '/school/corrections?workflow=grades&correction=fix&periodId=term',
      );
      child<CorrectionsController>(CorrectionsPage).choose('approve');
      await t.pumpAndSettle();
      expect(mark['score'], 13, reason: actions.toString());
      for (final path in ['/school', '/classes/class']) {
        await visit('$path/students/s/grades');
        expect(
          t
              .element(find.text('Maths').first)
              .levit
              .find<StudentGradesController>()
              .items('Maths')
              .single['score'],
          13,
        );
      }
      const profile = '/school/students/s/report-card?reportPeriod=term';
      await visit(profile);
      Future<void> perform(String key) async {
        final report = f.findController<ReportController>();
        report.prepare(key);
        await report.confirm('fr');
        await t.pumpAndSettle();
      }

      await perform('generate');
      await visit('$profile&modal=homeroom-comment');
      final editor = f.findController<ReportCommentsController>();
      editor.inputs['home']!.text = comment;
      editor.change(comment);
      await editor.save();
      await t.pumpAndSettle();
      await visit('/classes/class/report-cards/r?periodId=term');
      await perform('publish');
      expect(f.card['teacherComment'], comment);
      await perform('pdf');
      await visit('/classes/class/students/s/report-card?reportPeriod=term');
      final first = f.findController<ReportController>().card!;
      expect(first['status'], 'published');
      expect(first['overallAverage'], 13);
      mark['score'] = 14;
      await perform('generate');
      final controller = f.findController<ReportController>();
      expect(Map.of(controller.card!)..remove('revisedDraft'), first);
      controller.toggleVersion();
      await t.pumpAndSettle();
      expect(controller.card!['overallAverage'], 14);
      expect(controller.card!['status'], 'draft');
      expect(first['overallAverage'], 13);
      expect(actions, hasLength(8));
      await f.close(t);
    },
  );
}
