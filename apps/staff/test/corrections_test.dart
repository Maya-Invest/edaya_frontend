import 'dart:convert';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/corrections/correction_diff.dart';
import 'package:edaya_staff/features/corrections/corrections_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'incidents_test.dart' show IncidentFixture;

const _base = '/school/corrections';
const _time = '2026-01-14T11:45:00Z';
const _people = [
  {'id': 's', 'name': 'Trial'},
  {'id': 's2', 'name': 'Second'},
];

class _Fixture extends IncidentFixture {
  final String workflow;
  final requests = <Json>[];
  bool deny = false, foreign = false, failDecision = false, failPage = false;
  int decisionsMade = 0;
  Json subject(bool proposed) => switch (workflow) {
    'attendance' => {
      'workflow': workflow,
      'status': proposed ? 'present' : 'absent',
      'teacherExplanation': 'Check',
    },
    'discipline' => {
      'workflow': workflow,
      'kind': proposed ? 'positive' : 'minor_infraction',
      'studentIds': [if (proposed) 's2' else 's'],
    },
    'logbook' => {
      'workflow': workflow,
      'sessionNote': proposed
          ? '{"edayaLogbook":{"content":"Done","homework":["Read","Write"]}}'
          : 'Initial',
      'progress': [
        {
          'matterId': 'unit',
          'completed': proposed,
          'notes': proposed ? 'Finished' : null,
        },
      ],
    },
    _ => {
      'workflow': workflow,
      'teacherComment': proposed ? 'Strong' : 'Improving',
      'sections': [
        {'sectionId': 'unit', 'comment': proposed ? 'Complete' : null},
      ],
    },
  };
  Json get values => workflow == 'grades'
      ? {
          'changes': [
            {
              'studentId': 's',
              'before': {'score': 9},
              'proposed': {'score': 13},
            },
          ],
        }
      : {'before': subject(false), 'proposal': subject(true)};
  Json record(String id) => {
    'id': id,
    'schoolId': 'one',
    'status': 'pending',
    'workflow': workflow,
    'createdAt': _time,
    'title': 'Request $id',
    'className': 'First',
    'teacherName': 'Teacher',
    'students': _people,
    'version': 7,
    'reason': 'Check register',
    'revisions': [
      {'version': 1, 'reason': 'Earlier', 'at': _time, ...values},
    ],
    ...values,
    'consequences': [
      if (workflow == 'attendance') 'supersede_attendance_justification',
      if (workflow == 'discipline') 'review_discipline_outcomes',
      if (workflow == 'report_comments') 'replace_published_report',
    ],
  };
  Json detail(String id) => {
    'context': record(id),
    'correction': {...record(id), if (foreign) 'schoolId': 'other'},
    'history': [
      {'at': _time, 'action': 'submitted'},
    ],
    'allowedActions': {
      for (final k in decisions)
        k: !deny && (k != 'publish' || workflow == 'report_comments'),
    },
    'original': {
      'fieldNames': {'unit': 'Geometry'},
      if (workflow == 'report_comments')
        'documentOutcome': {'issuanceId': 'doc', 'status': 'failed'},
      if (workflow == 'logbook')
        'legacyOriginal': {
          'before': {
            'progress': [
              {'matterId': 'unit', 'completedPercentage': 40},
            ],
          },
          'proposal': {
            'progress': [
              {'matterId': 'unit', 'completedPercentage': 100},
            ],
          },
        },
    },
  };
  _Fixture(this.workflow) {
    extraGrants.addAll([
      'GRADE_VALIDATE',
      'ATTENDANCE_VALIDATE',
      'REPORT_CARD_REVIEW_COMMENTS',
      'REPORT_CARD_PUBLISH',
      'CLASS_LOGBOOK_VALIDATE',
    ]);
    responses['/core/queries/list-teacher-corrections'] = (r) async {
      final Json input = jsonDecode(r.body);
      requests.add(input);
      final next = input['offset'] != 0;
      if (next && failPage) throw StateError('retry page');
      return {
        'items': [record('a'), if (next) record('b')],
        'total': 3,
        'filters': {
          'classes': [
            {'value': 'class', 'label': 'First'},
          ],
          'students': [],
          'teachers': [],
        },
      };
    };
    responses['/core/queries/get-teacher-correction'] = (r) async =>
        detail(jsonDecode(r.body)['correctionId']);
    for (final cmd in [
      'retry-document-issuance',
      'publish-report-comment-correction',
      for (final action in ['approve', 'reject', 'withdraw']) ...[
        '$action-teacher-correction',
        '$action-assessment-marks-correction',
      ],
    ]) {
      responses['/core/commands/$cmd'] = (r) async {
        if (failDecision) throw StateError('retry decision');
        decisionsMade++;
        commands[cmd] = jsonDecode(r.body);
        return {};
      };
    }
  }
  Future<CorrectionsController> mountQueue(WidgetTester t, String path) async {
    await open(t, path, phone: true);
    expect(t.takeException(), isNull);
    return t
        .element(
          find.text(
            path.contains('correction=a') ? 'Check register' : 'Request a',
          ),
        )
        .levit
        .find<CorrectionsController>();
  }
}

void main() {
  test(
    'five workflow diffs, named sections, migration percentages and revisions',
    () {
      for (final workflow in correctionWorkflows) {
        final detail = _Fixture(workflow).detail('a');
        const labels = StaffLabels('en');
        final diff = correctionDiff(detail, labels);
        expect(
          diff,
          correctionDiff(
            detail,
            labels,
            revision: detail['correction']['revisions'].first,
          ),
        );
        final values = {for (final d in diff) d.label: d.proposed};
        switch (workflow) {
          case 'grades':
            expect(values['Trial · Score'], '13');
          case 'attendance':
            expect(values['Status'], 'Present');
          case 'discipline':
            expect(values['Students involved'], 'Second');
          case 'report_comments':
            expect(values['Geometry'], 'Complete');
          case 'logbook':
            expect(values['Geometry'], 'Finished');
            expect(values['Homework'], 'Read\nWrite');
            expect(legacyDiff(detail).single, (
              label: 'Geometry',
              before: '40%',
              proposed: '100%',
            ));
        }
      }
    },
  );
  testWidgets(
    'marks alias preserves searches, filters and grade period, validates UTC dates',
    (t) async {
      final f = _Fixture('grades');
      f.responses['/core/queries/get-academic-context'] = (_) async => {
        'school': {'id': 'one'},
        'years': [
          {
            'id': 'y',
            'schoolId': 'one',
            'name': '2026',
            'startDate': '2026-09-01',
            'endDate': '2027-06-01',
            'status': 'published',
          },
        ],
        'periods': [
          {
            'id': 'p',
            'academicYearId': 'y',
            'schoolId': 'one',
            'name': 'Fall',
            'startDate': '2026-09-01',
            'endDate': '2026-11-01',
          },
        ],
      };
      final c = await f.mountQueue(
        t,
        '/school/marks-review?search=Aya&workflow=discipline&classGroupId=class&studentId=s&teacherSubjectId=teacher&status=approved',
      );
      expect(c.uri.path, _base);
      expect(f.requests.single, containsPair('workflow', 'grades'));
      expect(f.requests.single['periodId'], 'p');
      expect(f.requests.single['limit'], 25);
      expect(c.status, 'approved');
      c.start.text = '2026-03-31';
      c.end.text = '2026-03-01';
      c.dates();
      expect(c.datesError, true);
      c.start.text = '2026-02-28';
      c.dates();
      await t.pumpAndSettle();
      expect(f.requests.last['from'], '2026-02-28T00:00:00.000Z');
      expect(f.requests.last['to'], '2026-03-01T23:59:59.999Z');
      c.reset();
      await t.pumpAndSettle();
      expect(c.query, {'search': 'Aya'});
      expect(f.requests.last.containsKey('periodId'), false);
      await f.close(t);
    },
  );
  testWidgets(
    'pagination retry, dedupe and next request retain queue and prior detail',
    (t) async {
      final f = _Fixture('logbook')..failPage = true;
      final c = await f.mountQueue(t, '$_base?correction=a&workflow=logbook');
      await c.next();
      await t.pumpAndSettle();
      expect(c.moreError, true);
      f.failPage = false;
      await c.next();
      await t.pumpAndSettle();
      expect(c.id, 'b');
      expect(c.data!.batch.items.length, 2);
      expect(c.parent?.queryParameters['correction'], 'a');
      c.back();
      await t.pumpAndSettle();
      expect(c.id, 'a');
      c.close();
      await t.pumpAndSettle();
      expect(c.query, {'workflow': 'logbook'});
      expect(f.requests.length, 3);
      await f.close(t);
    },
  );
  for (final (workflow, action) in [
    ('attendance', 'approve'),
    ('discipline', 'approve'),
    ('logbook', 'withdraw'),
    ('attendance', 'reject'),
    ('report_comments', 'publish'),
    ('grades', 'approve'),
    ('grades', 'reject'),
    ('grades', 'withdraw'),
  ]) {
    testWidgets(
      '$workflow $action uses the right versioned decision and confirmation',
      (t) async {
        final f = _Fixture(workflow);
        final c = await f.mountQueue(
          t,
          '$_base?workflow=$workflow&correction=a',
        );
        c.choose(action);
        await t.pumpAndSettle();
        final direct = action == 'approve' && workflow != 'attendance';
        if (!direct) {
          expect(c.action, action);
          expect(f.commands, isEmpty);
          if (action == 'reject') {
            await c.submit();
            expect(f.commands, isEmpty);
            c.reason.text = '  Invalid  ';
            c.updateReason(c.reason.text);
            f.failDecision = true;
            await c.submit();
            await t.pumpAndSettle();
            expect(c.failed, true);
            expect(c.reason.text.trim(), 'Invalid');
            f.failDecision = false;
          }
          await Future.wait([c.submit(), c.submit()]);
          await t.pumpAndSettle();
        }
        final target = action == 'publish'
            ? 'report-comment'
            : workflow == 'grades'
            ? 'assessment-marks'
            : 'teacher';
        final sent = f.commands['$action-$target-correction']!;
        expect(sent['expectedVersion'], 7);
        expect(sent['correctionId'], 'a');
        expect(
          sent['confirmConsequences'],
          workflow == 'grades' ? null : !direct && action != 'reject',
        );
        if (action == 'reject') expect(sent['reason'], 'Invalid');
        expect(f.decisionsMade, 1);
        expect(c.id, isNull);
        expect(c.workflow, workflow);
        await f.close(t);
      },
    );
  }
  testWidgets(
    'document retry refreshes only once and keeps the selected review',
    (t) async {
      final f = _Fixture('report_comments');
      final c = await f.mountQueue(t, '$_base?correction=a');
      await c.retryDocument();
      await t.pumpAndSettle();
      expect(f.commands.values.single['issuanceId'], 'doc');
      expect(f.requests.length, 2);
      expect(c.id, 'a');
      await f.close(t);
    },
  );
  testWidgets(
    'denied action links are inert and mismatched details are refused',
    (t) async {
      final f = _Fixture('discipline')..deny = true;
      final c = await f.mountQueue(t, '$_base?correction=a&action=approve');
      expect(c.action, null);
      c.choose('approve');
      await c.submit();
      expect(f.commands, isEmpty);
      f.foreign = true;
      await c.refresh();
      await t.pumpAndSettle();
      expect(c.denied, true);
      expect(c.detail, isNull);
      await f.close(t);
    },
  );
}
