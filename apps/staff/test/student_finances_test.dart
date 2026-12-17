import 'dart:async';
import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/billing/charge_controller.dart';
import 'package:edaya_staff/features/students/finances/student_finances_controller.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_profile_test.dart' show StudentProfileFixture;

const _query = '/s/finances';
const _scope = {'studentId': 's', 'academicYearId': 'y'};
const _source = 'sya:one:s:y:XOF';

class _Finance extends StudentProfileFixture {
  final posted = <Json>[];
  bool fail = false;
  Completer<void>? delay;
  final Json summary = {
    ..._scope,
    'currency': 'XOF',
    'accountId': _source,
    'outstanding': {'currency': 'XOF', 'amount': 3500},
    'overdue': {'currency': 'XOF', 'amount': 1000},
    'available': {'currency': 'XOF', 'amount': 0},
  };
  final Json statement = {
    ..._scope,
    'currency': 'XOF',
    'accountId': _source,
    'entrySum': 0,
    'projectedAvailable': 0,
    'charges': <Json>[
      {
        'id': 'f',
        'label': 'Scolarité',
        'remainingObligation': 3500,
        'status': 'partial',
      },
    ],
    'entries': <Json>[
      {
        'id': 'p1',
        'direction': 'credit',
        'amount': 2000,
        'sourceKind': 'payment_receipt',
        'effectiveAt': '2026-09-14T12:00:00Z',
        'resultingAvailableBalance': 2000,
      },
      {
        'id': 'p2',
        'direction': 'debit',
        'amount': 2000,
        'sourceKind': 'allocation_settle',
        'recordedAt': '2026-09-14T12:00:00Z',
        'resultingAvailableBalance': 0,
      },
    ],
  };
  _Finance() {
    extraGrants.addAll(['PAYMENT_READ', 'FINANCIAL_REPORT_READ']);
    responses['/core/queries/get-academic-context'] = (_) async => {
      'school': {'id': 'one', 'financeCurrency': 'XOF'},
      'periods': [],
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
    };
    responses['/core/queries/get-student-finance-summary'] = (r) async {
      expectSync(jsonDecode(r.body), _scope);
      await delay?.future;
      return summary;
    };
    responses['/core/queries/get-student-account-statement'] = (r) async {
      expectSync(jsonDecode(r.body), _scope);
      return statement;
    };
    responses['/core/queries/get-finance-billing-page'] = (r) async {
      expectSync(jsonDecode(r.body)['studentId'], 's');
      return {
        'total': 1,
        'rows': [
          {
            ..._scope,
            'id': 'b',
            'classId': 'class',
            'schoolId': 'one',
            'remaining': 3500,
            'netAmount': 3500,
            'allocatedAmount': 0,
            'label': 'Transport',
            'currency': 'XOF',
            'status': 'pending',
          },
        ],
      };
    };
    responses['/core/commands/request-document-issuance'] = (r) async {
      final Json cmd = jsonDecode(r.body);
      posted.add(cmd);
      if (fail) throw StateError('Connection lost');
      return {'id': 'document', ...cmd};
    };
  }
}

StudentFinancesController _controller(WidgetTester t) => t
    .element(find.text('Crédit disponible'))
    .levit
    .find<StudentFinancesController>();
void main() {
  testWidgets(
    'school statement signs, localized labels and idempotent document retry',
    (tester) async {
      final f = _Finance();
      await f.mount(tester, query: _query, phone: true);
      final c = _controller(tester);
      expect(c.data!.movements.map((e) => e.signedAmount), [2000, -2000]);
      expect(find.textContaining('Scolarité'), findsOneWidget);
      expect(find.text('Paiement reçu'), findsOneWidget);
      expect(c.options, hasLength(3));
      const key = 'account-statement.v1';
      f.fail = true;
      await c.issue(key, 'fr');
      expect(c.stateFor(key), InvoiceIssueState.failed);
      f.fail = false;
      await Future.wait([c.issue(key, 'fr'), c.issue(key, 'fr')]);
      await c.issue(key, 'fr');
      expect(c.stateFor(key), InvoiceIssueState.requested);
      expect(f.posted, hasLength(2));
      expect(f.posted.first, f.posted.last);
      expect(f.posted.first['sourceId'], _source);
      await f.close(tester);
    },
  );
  testWidgets(
    'unpaid charges before the first receipt come from the billing page',
    (tester) async {
      final f = _Finance()..summary.remove('accountId');
      await f.mount(tester, query: _query);
      final c = _controller(tester);
      expect(c.data!.charges.single.label, 'Transport');
      expect(c.data!.movements, isEmpty);
      expect(
        f.paths.where((p) => p.endsWith('get-student-account-statement')),
        isEmpty,
      );
      expect(c.options, ['invoice.v1', 'payment-reminder.v1']);
      await c.issue('account-statement.v1', 'fr');
      await c.issue('invoice.v1', 'fr');
      expect(f.posted.single['sourceId'], _source);
      await f.close(tester);
    },
  );
  testWidgets('profile access alone never triggers a payment read', (
    tester,
  ) async {
    final f = _Finance()..extraGrants.remove('PAYMENT_READ');
    await f.mount(tester, query: _query);
    expect(find.text('Accès refusé'), findsOneWidget);
    expect(
      f.paths.where((p) => p.endsWith('get-student-finance-summary')),
      isEmpty,
    );
    await f.close(tester);
  });
  testWidgets(
    'class profile verifies membership and independent statement grant',
    (tester) async {
      final f = _Finance()..extraGrants.remove('FINANCIAL_REPORT_READ');
      await f.mount(tester, path: '/classes/class/students', query: _query);
      final c = _controller(tester);
      expect(c.options, isNot(contains('account-statement.v1')));
      await c.issue('account-statement.v1', 'fr');
      expect(f.posted, isEmpty);
      await c.issue('payment-reminder.v1', 'fr');
      expect(f.posted.single['templateKey'], 'payment-reminder.v1');
      await f.close(tester);
    },
  );
  testWidgets('mismatched class placement stops before the statement', (
    tester,
  ) async {
    final f = _Finance();
    f.responses['/core/queries/get-student-profile'] = (_) async => {
      'profile': {
        'student': {'id': 's', 'schoolId': 'one'},
        'classId': 'other',
      },
    };
    await f.mount(tester, path: '/classes/class/students', query: _query);
    expect(
      f.paths.where((p) => p.endsWith('get-student-finance-summary')),
      isEmpty,
    );
    expect(find.text('Crédit disponible'), findsNothing);
    await f.close(tester);
  });
  testWidgets(
    'wrong statement identity, currency, duplicate rows and amount mismatches are rejected',
    (tester) async {
      final f = _Finance();
      await f.mount(tester, query: _query);
      final c = _controller(tester);
      for (final key in [
        'accountId',
        'studentId',
        'academicYearId',
        'currency',
        'entries',
        'entrySum',
        'charges',
      ]) {
        final original = f.statement[key];
        f.statement[key] = switch (key) {
          'entries' || 'charges' => [...original, ...original],
          'entrySum' => 2,
          _ => 'wrong',
        };
        await c.refresh();
        expect(c.data, isNull);
        expect(c.options, isEmpty);
        f.statement[key] = original;
      }
      await f.close(tester);
    },
  );
  testWidgets(
    'leaving the finance tab cancels a delayed summary before a second read',
    (tester) async {
      final f = _Finance();
      await f.mount(tester, query: _query);
      f.paths.clear();
      f.delay = Completer<void>();
      final pending = _controller(tester).refresh();
      await tester.pump();
      final p = tester
          .element(find.text('Finances'))
          .levit
          .find<StudentProfileController>();
      p.tab('profile');
      await tester.pumpAndSettle();
      f.delay!.complete();
      await pending;
      await tester.pumpAndSettle();
      expect(
        f.paths.where((p) => p.endsWith('get-student-account-statement')),
        isEmpty,
      );
      await f.close(tester);
    },
  );
}
