import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/report_cards/class_reports_controller.dart';
import 'package:edaya_staff/features/report_cards/class_reports_page.dart';
import 'package:edaya_staff/features/report_cards/report.dart';
import 'package:edaya_staff/features/report_cards/report_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'student_documents_test.dart' show DocumentsFixture;

const base = '/classes/class/report-cards';
const draft = <String, dynamic>{
  'id': 'r',
  'classGroupId': 'class',
  'studentId': 's',
  'academicYearId': 'y',
  'periodId': 'term',
  'gradingPolicyRevision': 3,
  'reportConfigurationRevision': 4,
  'version': 7,
  'status': 'draft',
  'overallAverage': 13,
  'sectionResults': [
    {
      'sectionKind': 'subject',
      'sectionId': 'subject:math',
      'name': 'Maths',
      'average': 14,
      'comment': 'Good',
    },
  ],
};

class ReportsFixture extends DocumentsFixture {
  ReportsFixture() {
    extraGrants.addAll(['REPORT_CARD_READ', 'REPORT_CARD_COMMENT']);
    responses['/core/entities/class-groups/list'] = (_) async => [
      {
        'id': 'class',
        'name': 'Class A',
        'schoolId': 'one',
        'academicYearId': 'y',
        'gradeLevelId': 'level',
      },
    ];
    responses['/core/reports/class-roster'] = (r) async {
      final query = r.url.queryParameters;
      queries.add(query);
      final more = query.containsKey('cursor');
      return {
        'items': [
          {
            'studentId': more ? 'b' : 's',
            'studentName': more ? 'Student B' : 'Student A',
            if (query['status'] != 'none') 'report': card,
          },
        ],
        'matchedPupils': 2,
        'nextCursor': more ? null : 'next',
      };
    };
    responses['/core/entities/students/s'] = (_) async => {
      'id': 's',
      'firstName': 'Aya',
      'lastName': 'Bamba',
      'schoolId': 'one',
    };
    responses['/core/entities/results/r'] = (_) async => card;
    responses['/core/entities/results/list'] = (_) async => batch
        ? [
            for (var i = 0; i < 51; i++)
              {...card, 'status': 'published', 'id': 'r$i', 'studentId': 's$i'},
            {
              ...card,
              'status': 'published',
              'id': 'foreign',
              'classGroupId': 'other',
            },
          ]
        : [
            card,
            {
              ...card,
              'id': 'foreign',
              'studentId': 'other',
              'overallAverage': 99,
            },
          ];
    for (final action in [
      'generate-report-card-result',
      'publish-report-card-result',
      'write-homeroom-report-comment',
      'write-report-card-section-comments',
      'request-document-issuance',
      'request-document-issuance-batch',
    ]) {
      responses['/core/commands/$action'] = (r) async {
        final Json value = jsonDecode(r.body);
        sent.add(value);
        if (conflict) throw ApiError(409, null);
        if (failSecond && value['studentId'] == 'b') throw ApiError(503, null);
        if (action == 'request-document-issuance-batch') {
          return {
            'items': [
              for (final item in rows(value['items']))
                {
                  'sourceId': item['sourceId'],
                  if (!failSecond || item['sourceId'] != 'r2')
                    'issuanceId': 'issued',
                },
            ],
          };
        }
        if (action == 'publish-report-card-result') {
          card = {...draft, 'status': 'published', 'version': 8};
        }
        return card;
      };
    }
  }
  Json card = Map.of(draft);
  bool failSecond = false, conflict = false, batch = false;
  final sent = <Json>[], queries = <Map<String, String>>[];
  late WidgetTester tester;
  late StaffRouter router;
  Future<void> start(WidgetTester t, String path) async {
    tester = t;
    await t.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (s) {
          configureStaff(s, createAuth: auth, initialLocation: path);
          router = s.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await t.pumpAndSettle();
  }

  T findController<T extends Object>() => tester
      .element(
        find
            .descendant(
              of: find.byType(
                T == ClassReportsController ? ClassReportsPage : ReportPage,
              ),
              matching: find.byType(Text),
            )
            .last,
      )
      .levit
      .find<T>();
}

void main() {
  test('rejects pending, unversioned and stale drafts', () {
    expect(publishable(draft), isTrue);
    for (final patch in [
      {
        'pendingAssessmentIds': ['a'],
      },
      {
        'pendingCorrectionIds': ['c'],
      },
      {'version': null},
      {'reportConfigurationRevision': null},
      {'gradingPolicyRevision': null},
      {'calculationStale': true},
      {'status': 'published'},
    ]) {
      expect(publishable({...draft, ...patch}), isFalse);
    }
    expect(
      reportedGrade({
        'grading': {'reportedValue': 15, 'decimalPlaces': 2, 'maximum': 20},
      }),
      '15.00 / 20',
    );
  });
  test('annual target selection and ambiguous terms', () {
    final annual = {
      ...draft,
      'periodId': 'annual',
      'aggregation': {'source': 'report_cards'},
    };
    final s = ReportSelection(
      [draft, annual],
      [],
      {'reportPeriod': 'annual'},
      'term',
    );
    expect(s.visible, annual);
    expect(ReportSelection([draft, draft], [], {}, 'term').ambiguous, isTrue);
  });
  testWidgets(
    'cursor, generated filter and partial class generation skip confirmed pupils',
    (t) async {
      final f = ReportsFixture()..failSecond = true;
      await f.start(t, '$base?periodId=term&status=generated&q=Student');
      final c = f.findController<ClassReportsController>();
      expect(f.queries.last['status'], 'draft');
      await c.more();
      expect(c.data!.items, hasLength(2));
      c.prepare('generate');
      await c.run('fr');
      expect(c.done, 1);
      expect(c.issue, 'partial');
      expect(f.queries.last['status'], 'none');
      expect(f.queries.last.containsKey('q'), isFalse);
      f.failSecond = false;
      await c.run('fr');
      expect(f.sent.map((e) => e['studentId']), ['s', 'b', 'b']);
      expect(f.sent[1], f.sent[2]);
      expect(c.done, 2);
      await f.close(t);
    },
  );
  testWidgets(
    'export chunks, reject foreign results and retry failed item only',
    (t) async {
      final f = ReportsFixture()
        ..failSecond = true
        ..batch = true;
      await f.start(t, '$base?periodId=term');
      final c = f.findController<ClassReportsController>();
      c.prepare('export');
      await c.run('en');
      expect(c.done, 50);
      f.failSecond = false;
      await c.run('en');
      expect(f.sent.map((e) => e['items'].length), [50, 1, 1]);
      expect(f.sent.last['items'].single['sourceId'], 'r2');
      expect(c.done, 51);
      await f.close(t);
    },
  );
  testWidgets('wrong class never renders report', (t) async {
    final f = ReportsFixture()..card = {...draft, 'classGroupId': 'foreign'};
    await f.start(t, '$base/r?periodId=term');
    expect(find.text('Maths'), findsNothing);
    expect(f.paths.contains('/core/entities/students/s'), isFalse);
    await f.close(t);
  });
  testWidgets('review draft, publish and keep previous version unchanged', (
    t,
  ) async {
    final published = {
      ...draft,
      'version': 6,
      'status': 'published',
      'overallAverage': 10,
      'revisedDraft': draft,
    };
    final f = ReportsFixture()..card = published;
    await f.start(t, '$base/r?periodId=term');
    final c = f.findController<ReportController>();
    expect(c.selection.reviewing, isTrue);
    expect(c.canComment, isFalse);
    c.toggleVersion();
    await t.pumpAndSettle();
    expect(c.canPublish, isFalse);
    expect(c.card!['overallAverage'], 10);
    c.toggleVersion();
    await t.pumpAndSettle();
    c.prepare('publish');
    expect(f.sent, isEmpty);
    await c.confirm('en');
    await t.pumpAndSettle();
    final body = f.sent.single;
    expect(body['reviewedDraftVersion'], 7);
    expect(body['reviewedGradingRevision'], 3);
    expect(body['reviewedReportConfigurationRevision'], 4);
    expect(c.card!['status'], 'published');
    expect(published['overallAverage'], 10);
    await f.close(t);
  });
  for (final origin in ['/school/students', '/classes/class/students']) {
    testWidgets(
      '$origin uses the current student and period and retains a prior placement',
      (t) async {
        final f = ReportsFixture()
          ..card = {...draft, 'classGroupId': 'prior', 'status': 'published'};
        await f.start(t, '$origin/s/report-card?reportPeriod=term');
        final c = f.findController<ReportController>();
        expect(c.card!['id'], 'r');
        expect(c.canComment, isFalse);
        c.prepare('pdf');
        await c.confirm('fr');
        await t.pumpAndSettle();
        expect(f.sent.single['sourceId'], 'r');
        expect(f.sent.single['classGroupId'], 'prior');
        await f.close(t);
      },
    );
  }
  testWidgets('stale homeroom edit stays in place without blind retry', (
    t,
  ) async {
    final f = ReportsFixture()..conflict = true;
    await f.start(t, '$base/r?periodId=term&modal=homeroom-comment');
    final c = f.findController<ReportCommentsController>();
    c.inputs['home']!.text = 'Revision';
    c.change('');
    await c.save();
    await c.save();
    expect(c.issue, 'stale');
    expect(f.sent.single['id'], 'r');
    expect(f.sent.single.containsKey('resultId'), isFalse);
    expect(f.sent.single['expectedVersion'], 7);
    expect(c.inputs['home']!.text, 'Revision');
    await f.close(t);
  });
  testWidgets('section comment clears one target with stable version', (
    t,
  ) async {
    final f = ReportsFixture();
    await f.start(
      t,
      '/school/students/s/report-card?reportPeriod=term&modal=report-comments&modalTarget=subject:math',
    );
    final c = f.findController<ReportCommentsController>();
    c.inputs.values.single.clear();
    c.change('');
    await c.save();
    await t.pumpAndSettle();
    expect(f.sent.single['id'], 'r');
    expect(f.sent.single.containsKey('resultId'), isFalse);
    expect(f.sent.single['sections'].single, {
      'sectionId': 'subject:math',
      'comment': null,
    });
    expect(f.sent.single['expectedVersion'], 7);
    await f.close(t);
  });
}
