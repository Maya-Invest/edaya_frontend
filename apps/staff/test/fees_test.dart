import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/finance_amount.dart';
import 'package:edaya_staff/features/fees/fees_controller.dart';
import 'package:edaya_staff/features/fees/fees_page.dart';
import 'package:edaya_staff/features/fees/fees_service.dart';
import 'package:edaya_staff/features/fees/fee_editor_controller.dart';
import 'package:edaya_staff/features/fees/fee_assignment_controller.dart';
import 'package:edaya_staff/features/fees/fee_runs_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/finance_fixture.dart';
import 'package:edaya_staff/common/models/workspace.dart';

const context = {'schoolId': 'one', 'academicYearId': 'year'};
const catalogGrant = 'FINANCIAL_CONFIG_READ',
    manage = 'FINANCIAL_CATALOG_MANAGE';
const base = '/finance/fees';
Json fee(int i) => {
  ...context,
  'name': 'Meal $i',
  'shortName': 'M$i',
  'status': i == 0 ? 'archived' : 'active',
  'category': 'meals',
  'id': 'f$i',
  'currency': 'USD',
  'defaultPrice': 1234,
  'autoBilling': {'mode': 'off'},
  'billingTerms': {'kind': 'one_time', 'installments': []},
};

class _Data extends FinanceFixture<FeesController> {
  _Data({
    super.grants = const [
      catalogGrant,
      manage,
      'PAYMENT_RECORD',
      'PAYMENT_READ',
      'STUDENT_READ',
    ],
  });
  final catalog = [fee(0), fee(1)];
  bool automatic = true;
  final runs = <Json>[];
  final candidates = List<Json>.generate(
    105,
    (i) => {
      'id': 's$i',
      'firstName': 'Test',
      'lastName': 'Student $i',
      'classId': 'c',
    },
  );
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    if (path.startsWith('/core/directory/students')) {
      final q = Uri.parse(path).queryParameters;
      final offset = int.parse(q['offset']!);
      return {
            'total': candidates.length,
            'rows': candidates.skip(offset).take(100).toList(),
          }
          as T;
    }
    if (path.endsWith('student-service-enrollments/list')) {
      return <Json>[
            {...context, 'studentId': 's0', 'catalogServiceId': 'f1'},
          ]
          as T;
    }
    final body = options!.body as Json;
    if (path.endsWith('catalog-services/list')) {
      expectSync(body['schoolId'], 'one');
      expectSync(body['academicYearId'], 'year');
      return catalog.skip(body[r'$offset']).take(body[r'$limit']).toList() as T;
    }
    if (path.endsWith('finance-overview')) {
      return {
            ...context,
            'netBilled': 1234,
            'applied': 0,
            'currency': 'USD',
            'outstanding': 1234,
            'overdue': 100,
            'overdueStudents': 1,
            'studentsAssigned': 1,
          }
          as T;
    }
    if (path.endsWith('get-auto-billing-options')) {
      return {
            'canConfigureAutomatic': automatic,
            'gradeLevels': [
              {'id': 'g', 'label': 'Grade'},
            ],
            'placementStatuses': [],
          }
          as T;
    }
    if (path.endsWith('get-fee-auto-billing')) return {'runs': runs} as T;
    writes.add(body);
    await slow?.future;
    if (error != null) throw ApiError(error!, null);
    if (path.endsWith('retry-auto-billing')) return {'id': body['runId']} as T;
    if (path.endsWith('-in-service')) {
      final ids = body['studentIds'] ?? [body['studentId']];
      final data = <Json>[
        for (final sid in ids)
          {
            ...context,
            'id': ids.length == 1 ? body['id'] : '${body["id"]}:$sid',
            'studentId': sid,
            'catalogServiceId': 'f1',
          },
      ];
      return (body['studentIds'] == null ? data.single : data) as T;
    }
    final id = body['id'];
    final original = catalog.where((r) => r['id'] == id).firstOrNull;
    final saved = <String, dynamic>{
      ...fee(0),
      ...?original,
      ...body,
      if (path.endsWith('activate-catalog-service')) 'status': 'active',
      if (path.endsWith('archive-catalog-service')) 'status': 'archived',
    };
    catalog.removeWhere((r) => r['id'] == id);
    catalog.add(saved);
    return saved as T;
  }

  @override
  Widget buildPage(Workspace work) => FeesPage(work);
  FeeEditorController form(WidgetTester tester) => tester
      .element(find.byType(FilledButton).last)
      .levit
      .find<FeeEditorController>();
}

void main() {
  testWidgets('failed run checks retry authority and idempotent attempt', (
    tester,
  ) async {
    for (final allowed in [true, false]) {
      final f = _Data()..automatic = allowed;
      f.runs.add({
        'id': 'run',
        'status': 'failed',
        'createdCount': 0,
        'skippedCount': 1,
        'createdAt': '2026-01-01T12:00:00Z',
      });
      await f.open(tester, '$base/f1?modal=retry-billing&modalTarget=run');
      final c = tester
          .element(find.text('Failed'))
          .levit
          .find<FeeRunsController>();
      expect(c.retryId, allowed ? 'run' : null);
      f.error = 503;
      await c.confirm();
      f.error = null;
      await c.confirm();
      await tester.pumpAndSettle();
      if (allowed) {
        expect(f.writes, hasLength(2));
        expect(f.writes.first, f.writes.last);
        expect(c.data!.single['status'], 'pending');
        expect(f.router.address.hasQuery, isFalse);
      } else {
        expect(f.writes, isEmpty);
      }
      await f.close(tester);
    }
  });
  testWidgets(
    'single fee excludes active assignments and retries with original id',
    (tester) async {
      final f = _Data();
      await f.open(tester, '$base/f1?modal=assign-fee');
      final c = tester
          .element(find.byType(DeskSearchField))
          .levit
          .find<FeeAssignmentController>();
      expect(c.matched.length, 104);
      expect(c.matched.first['id'], 's1');
      c.toggle(c.matched.first);
      c.changeDate('2027-02-29');
      expect(c.ready, isFalse);
      c.changeDate('2027-02-28');
      c.changePrice('3.499');
      expect(c.ready, isFalse);
      c.changePrice('3.49');
      f.error = 503;
      await c.submit();
      expect(c.issue, AssignmentIssue.uncertain);
      f.error = null;
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.first, f.writes.last);
      expect(f.writes.first['priceOverride'], 349);
      expect(f.router.address.path, '/finance/billing/${f.writes.first["id"]}');
      await f.close(tester);
    },
  );
  testWidgets('batch limit, filtered selections and return to billing', (
    tester,
  ) async {
    final f = _Data();
    await f.open(tester, '$base/f1?modal=assign-fee', narrow: true);
    final c = tester
        .element(find.byType(DeskSearchField))
        .levit
        .find<FeeAssignmentController>();
    c.setBatch(true);
    for (final student in c.matched) {
      c.toggle(student);
    }
    expect(c.count, 100);
    c.type('Student 103');
    expect(c.hiddenSelection.length, 100);
    expect(c.ready, isTrue);
    await c.submit();
    await tester.pumpAndSettle();
    expect(f.writes.single['studentIds'], hasLength(100));
    expect(f.router.address.toString(), '/finance/billing?fee=f1');
    await f.close(tester);
  });
  testWidgets('no assignment on archived records or without record grants', (
    tester,
  ) async {
    for (final id in ['f0', 'f1']) {
      final f = _Data(grants: [catalogGrant, if (id == 'f0') 'PAYMENT_RECORD']);
      await f.open(tester, '$base/$id?modal=assign-fee');
      expect(f.list.assignable, isFalse);
      expect(f.writes, isEmpty);
      await f.close(tester);
    }
  });
  test(
    'currency precision uses integer minor units through the exact web boundary',
    () {
      final usd = FinanceAmount('USD');
      expect(usd.parse('1 234,56'), 123456);
      expect(usd.parse('0.29'), 29);
      expect(usd.parse('0.009'), isNull);
      expect(usd.parse('5e2'), isNull);
      expect(usd.parse('90071992547409.91'), FinanceAmount.max);
      expect(usd.parse('90071992547409.92'), isNull);
      expect(usd.input(FinanceAmount.max), '90071992547409.91');
      expect(FinanceAmount('XOF').parse('2.1'), isNull);
      expect(FinanceAmount('XOF').parse('20'), 20);
      expect(FinanceAmount('KWD').parse('1.001'), 1001);
    },
  );
  test('fee service fails closed on foreign school and year', () async {
    for (final key in context.keys) {
      final f = _Data();
      f.catalog.first[key] = 'bad';
      await expectLater(FeesService(f.work()).list(), throwsFormatException);
    }
  });
  testWidgets(
    'finance redirects to fees with no inherited action. Limited grants hide overview and edits',
    (tester) async {
      final f = _Data(grants: const [catalogGrant]);
      await f.open(tester, '/finance?modal=create');
      expect(f.router.address.toString(), base);
      expect(f.list.manage, isFalse);
      expect(f.paths.where((p) => p.contains('overview')), isEmpty);
      expect(find.text('Add fee'), findsNothing);
      f.router.open(Uri.parse('$base/f0?modal=activate&modalTarget=f0'));
      await tester.pumpAndSettle();
      expect(f.list.request, isNull);
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'catalog preserves filters, exports all matches, and pages by 50',
    (tester) async {
      final f = _Data()..catalog.addAll(List.generate(500, (i) => fee(i + 2)));
      await f.open(tester, '$base?category=meals&status=active&q=meal');
      expect(
        f.paths.where((p) => p.endsWith('catalog-services/list')),
        hasLength(2),
      );
      expect(f.list.csv, hasLength(502));
      expect(f.list.limit, 50);
      final next = find.text(f.list.matched[50].name, skipOffstage: false);
      expect(next, findsNothing);
      f.list.more();
      await tester.pump();
      expect(f.list.limit, 100);
      expect(next, findsOneWidget);
      f.list.view(f.list.matched.first);
      await tester.pumpAndSettle();
      expect(f.list.item?.id, 'f1');
      f.list.view();
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters, {
        'q': 'meal',
        'category': 'meals',
        'status': 'active',
      });
      await f.close(tester);
    },
  );
  testWidgets(
    'narrow dark form rejects incomplete schedules and invalid automatic audiences',
    (tester) async {
      final f = _Data();
      await f.open(tester, '$base?modal=create', narrow: true);
      final c = f.form(tester);
      c.change('name', 'Frais');
      c.change('price', '0');
      expect(c.ready, isFalse);
      c.change('price', '24.29');
      c.addPart();
      c.addPart();
      c.change('label0', 'A');
      c.change('label1', 'B');
      c.change('percentage0', '37.25');
      c.change('percentage1', '62');
      expect(c.ready, isFalse);
      c.change('percentage1', '62,75');
      c.change('dueDate1', '2026-02-30');
      expect(c.ready, isFalse);
      c.change('dueDate1', '2026-02-28');
      c.change('mode', 'matching');
      c.select(true, {});
      expect(c.ready, isFalse);
      c.toggle(true, 'g', true);
      await tester.pumpAndSettle();
      expect(c.ready, isTrue);
      expect(c.payload()['defaultPrice'], 2429);
      expect(c.payload()['autoBilling']['gradeLevelIds'], ['g']);
      c.cancel();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(c.active, isTrue);
      await f.close(tester);
    },
  );
  testWidgets(
    'no implicit automatic grant, one ID and unchanged payload on uncertain retry',
    (tester) async {
      final f = _Data(grants: const [catalogGrant, manage])..error = 503;
      await f.open(tester, '$base?modal=create');
      final c = f.form(tester);
      c.change('name', 'Exam');
      c.change('price', '10');
      expect(c.autoAllowed, isFalse);
      await c.save();
      expect(c.issue, FeeIssue.uncertain);
      c.change('price', '20');
      expect(c.payload()['defaultPrice'], 1000);
      f.error = null;
      await c.save();
      await tester.pumpAndSettle();
      expect(f.writes.first.containsKey('autoBilling'), isFalse);
      expect(f.writes.first, equals(f.writes.last));
      expect(f.list.item?.name, 'Exam');
      await f.close(tester);
    },
  );
  testWidgets('wrong target and archived edits are unavailable', (
    tester,
  ) async {
    final f = _Data();
    await f.open(tester, '$base/f1?modal=archive&modalTarget=f0');
    expect(f.list.request, isNull);
    f.router.open(Uri.parse('$base/f0?modal=edit&modalTarget=f0'));
    await tester.pumpAndSettle();
    expect(f.list.request, isNull);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'canonical record, one activation, and stale reply cannot navigate',
    (tester) async {
      final f = _Data()..slow = Completer<void>();
      await f.open(tester, '$base?modal=activate&modalTarget=f0');
      expect(f.router.address.path, '$base/f0');
      final c = f.form(tester);
      final one = c.save(), again = c.save();
      await tester.pump();
      expect(f.writes, hasLength(1));
      f.session.active = null;
      f.slow!.complete();
      await Future.wait([one, again]);
      expect(f.router.address.queryParameters['modal'], 'activate');
      await f.close(tester);
    },
  );
}
