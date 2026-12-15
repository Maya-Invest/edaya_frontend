import 'dart:convert';
import 'package:edaya_staff/features/students/documents/annual_report_controller.dart';
import 'package:edaya_staff/features/students/documents/student_documents_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_profile_test.dart' show StudentProfileFixture;

class DocumentsFixture extends StudentProfileFixture {
  bool stale = false, published = false;
  bool revisedSource = false;
  DocumentsFixture() {
    extraGrants.addAll([
      'DOCUMENT_VOID',
      'PAYMENT_READ',
      'REPORT_CARD_GENERATE',
      'REPORT_CARD_PUBLISH',
      'REPORT_CARD_EXPORT',
    ]);
    responses['/core/queries/get-academic-context'] = (_) async => {
      'school': {'id': 'one'},
      'years': [
        {
          'id': 'y',
          'schoolId': 'one',
          'name': '2026',
          'startDate': '2026-01-01',
          'endDate': '2026-12-31',
          'status': 'published',
        },
      ],
      'periods': [
        for (final key in ['term', 'annual'])
          {
            'id': key,
            'schoolId': 'one',
            'academicYearId': 'y',
            'name': key,
            'startDate': '2026-01-01',
            'endDate': key == 'term' ? '2026-04-30' : '2026-12-31',
            'isPublished': true,
          },
      ],
    };
    responses['/core/queries/get-student-finance-summary'] = (_) async => {
      'currency': 'XOF',
      'studentId': 's',
    };
    responses['/core/queries/list-document-templates'] = (_) async => [
      for (final key in [
        'schooling-certificate.v1',
        'withdrawal-certificate.v1',
        'convocation.v1',
        'invoice.v1',
      ])
        {
          'templateKey': key,
          'titles': {'fr': key},
        },
    ];
    responses['/core/queries/list-document-issuances'] = (_) async => [
      for (final status in ['ready', 'failed', 'unrelated'])
        {
          'id': status,
          'studentId': status == 'unrelated' ? 'other' : 's',
          'academicYearId': 'y',
          'schoolId': 'one',
          'status': status,
          'templateKey': 'schooling-certificate.v1',
        },
    ];
    responses['/core/entities/results/list'] = (_) async => [
      {
        'id': 'first',
        'studentId': 's',
        'periodId': 'term',
        'status': 'published',
        'version': stale ? 2 : 1,
        if (revisedSource) 'revisedDraft': {'status': 'draft'},
      },
      {
        'id': 'report',
        'studentId': 's',
        'periodId': 'annual',
        'status': published ? 'published' : 'draft',
        'version': 3,
        'reportConfigurationRevision': 7,
        'gradingPolicyRevision': 5,
        'aggregation': {
          'source': 'report_cards',
          'sourcePeriodIds': ['term'],
          'sourceReportVersions': [
            {'periodId': 'term', 'resultId': 'first', 'version': 1},
          ],
        },
      },
    ];
    for (final key in [
      'generate-report-card-result',
      'publish-report-card-result',
      'request-document-issuance',
      'retry-document-issuance',
      'void-document-issuance',
    ]) {
      responses['/core/commands/$key'] = (r) async {
        commands[key] = jsonDecode(r.body);
        if (key == 'publish-report-card-result') published = true;
        return {};
      };
    }
  }
}

void main() {
  testWidgets(
    'existing and missing placements, currency, target ownership and retry',
    (t) async {
      final f = DocumentsFixture();
      await f.mount(t, query: '/s/documents', phone: true);
      final d = t
          .element(find.text('schooling-certificate.v1'))
          .levit
          .find<StudentDocumentsController>();
      expect(d.source('schooling-certificate.v1'), 'enr-s');
      expect(d.source('withdrawal-certificate.v1'), null);
      expect(d.source('invoice.v1'), 'sya:one:s:y:XOF');
      expect(d.data!.history.length, 2);
      final history = find.text('Versions précédentes');
      await t.ensureVisible(history);
      await t.tap(history);
      await t.pumpAndSettle();
      expect(d.expanded('schooling-certificate.v1'), isTrue);
      await t.tap(history);
      await t.pumpAndSettle();
      expect(d.expanded('schooling-certificate.v1'), isFalse);
      await d.run(d.data!.history.last);
      await t.pumpAndSettle();
      expect(f.commands['retry-document-issuance']!['issuanceId'], 'failed');
      d.revoke(d.data!.history.first);
      await t.pumpAndSettle();
      final c = t
          .element(find.text('Confirmer l’annulation'))
          .levit
          .find<StudentDocumentsController>();
      await c.save('fr');
      expect(c.invalid, true);
      expect(f.commands.containsKey('void-document-issuance'), false);
      c.fields['reason']!.text = 'Correction';
      await c.save('fr');
      await t.pumpAndSettle();
      expect(f.commands['void-document-issuance']!['issuanceId'], 'ready');
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets('convocation fields required and sent as one scoped command', (
    t,
  ) async {
    final f = DocumentsFixture();
    await f.mount(
      t,
      query: '/s/documents?modal=generate-document&modalTarget=convocation.v1',
    );
    final d = t
        .element(find.text('Générer le PDF'))
        .levit
        .find<StudentDocumentsController>();
    await d.save('fr');
    expect(d.invalid, true);
    for (final entry in d.fields.entries) {
      entry.value.text = entry.key;
    }
    await d.save('fr');
    await t.pumpAndSettle();
    final issue = f.commands['request-document-issuance']!;
    expect(issue['studentId'], 's');
    expect(issue['sourceId'], 's');
    expect(issue['templateKey'], 'convocation.v1');
    expect(issue['staffFields'], {
      for (final key in convocationFields) key: key,
    });
    await f.close(t);
  });
  testWidgets('restricted template cannot issue or fetch private supplements', (
    t,
  ) async {
    final f = DocumentsFixture()..extraGrants.clear();
    await f.mount(
      t,
      query: '/s/documents?modal=generate-document&modalTarget=invoice.v1',
    );
    expect(find.text('Générer le PDF'), findsNothing);
    expect(
      f.paths.any(
        (p) => p.contains('finance-summary') || p.contains('placement-history'),
      ),
      false,
    );
    await f.close(t);
  });
  testWidgets(
    'annual publication checks source versions, weight and all reviewed revisions',
    (t) async {
      final f = DocumentsFixture()..stale = true;
      await f.mount(
        t,
        query: '/s/documents?modal=annual-report-card',
        phone: true,
      );
      final c = t
          .element(find.text('Calculer les résultats'))
          .levit
          .find<AnnualReportController>();
      c.select('annual');
      expect(c.ready, false);
      expect(c.canPublish, false);
      f.stale = false;
      await c.refresh();
      await t.pumpAndSettle();
      expect(c.ready, true);
      f.revisedSource = true;
      await c.refresh();
      await t.pumpAndSettle();
      expect(c.canCompute, false);
      expect(c.canPublish, false);
      f.revisedSource = false;
      await c.refresh();
      await t.pumpAndSettle();
      expect(c.ready, true);
      c.change('term', '0');
      expect(c.canCompute, false);
      c.change('term', '2');
      expect(c.canCompute, true);
      expect(c.ready, false);
      await c.submit('generate', 'fr');
      await t.pumpAndSettle();
      expect(
        f.commands['generate-report-card-result']!['aggregation']['periodWeightsByPeriodId'],
        {'term': 2},
      );
      c.change('term', '1');
      expect(c.canPublish, true);
      await c.submit('publish', 'fr');
      await t.pumpAndSettle();
      final payload = f.commands['publish-report-card-result']!;
      expect(payload['reviewedDraftVersion'], 3);
      expect(payload['reviewedGradingRevision'], 5);
      expect(payload['reviewedReportConfigurationRevision'], 7);
      expect(c.canIssue, true);
      await c.submit('issue', 'fr');
      await t.pumpAndSettle();
      expect(f.commands['request-document-issuance']!['sourceId'], 'report');
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
}
