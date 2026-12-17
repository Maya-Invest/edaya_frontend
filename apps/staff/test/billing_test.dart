import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/billing/billing_controller.dart';
import 'package:edaya_staff/features/billing/billing_page.dart';
import 'package:edaya_staff/features/billing/charge_controller.dart';
import 'package:edaya_staff/features/billing/charge_activity_controller.dart';
import 'package:edaya_staff/features/billing/charge_action_controller.dart';
import 'package:edaya_staff/features/billing/finance_editor.dart';
import 'package:edaya_staff/features/billing/payment_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'support/feature_fields.dart';
import 'support/finance_fixture.dart';
import 'fees_test.dart' show fee;

const context = {'schoolId': 'one', 'academicYearId': 'year'};
const base = '/finance/billing';
Json invoice(int i) => {
  ...context,
  'id': 'c$i',
  'createdAt': '2026-08-01T10:00:00Z',
  'enrollmentId': 'e$i',
  'studentId': 's$i',
  'studentName': 'Student $i',
  'classId': 'cl',
  'label': 'Charge $i',
  'catalogServiceId': 'f1',
  'currency': 'USD',
  'expectedAmount': 1250,
  'allocatedAmount': 100,
  'remaining': 1150,
  'netAmount': 1250,
  'status': 'partial',
  'availableCredit': 400,
  'overdue': 250,
  'accountId': 'a$i',
  'installments': [
    {
      'id': 'a',
      'label': 'Part A',
      'expectedAmount': 600,
      'dueDate': '2026-09-03',
    },
    {
      'id': 'b',
      'label': 'Part B',
      'expectedAmount': 650,
      'dueDate': '2026-12-15',
    },
  ],
};

class _Data extends FinanceFixture<BillingController> {
  _Data({
    super.grants = const [
      'PAYMENT_READ',
      'PAYMENT_RECORD',
      'PAYMENT_ALLOCATE',
      'PAYMENT_CANCEL',
      'STUDENT_READ',
    ],
  });
  final invoices = [invoice(0)];
  final queries = <Json>[];
  int? failedOffset;
  bool deniedCatalog = false;
  bool badPreview = false;
  bool wrongHistory = false;
  @override
  Widget buildPage(Workspace work) => BillingPage(work);
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    if (path.endsWith('student-service-enrollments/e0')) {
      return {
            ...context,
            'id': 'e0',
            'studentId': 's0',
            'enrolledAt': '2026-09-01',
            'acceptedTerms': {
              'name': 'Charge 0',
              'price': 1250,
              'billingTerms': <String, dynamic>{},
            },
          }
          as T;
    }
    final body = options!.body as Json;
    if (path.endsWith('catalog-services/list')) {
      if (deniedCatalog) throw ApiError(403, null);
      return <Json>[fee(1)] as T;
    }
    if (path.endsWith('get-finance-billing-page')) {
      queries.add(body);
      final offset = body['offset'];
      if (offset == failedOffset) throw ApiError(503, null);
      return {
            'rows': invoices.skip(offset).take(body['limit']).toList(),
            'total': invoices.length,
          }
          as T;
    }
    if (path.endsWith('get-finance-billing-detail')) {
      return invoices.where((r) => r['id'] == body['chargeId']).firstOrNull
          as T;
    }
    if (path.endsWith('get-student-finance-summary')) {
      return {
            'studentId': 's0',
            'accountId': 'a0',
            'academicYearId': 'year',
            'currency': 'USD',
            'available': {'amount': 400, 'currency': 'USD'},
          }
          as T;
    }
    if (path.endsWith('get-payment-settlement-history')) {
      return {
            'accountId': wrongHistory ? 'other' : 'a0',
            'studentId': 's0',
            'academicYearId': 'year',
            'currency': 'USD',
            'payments': <Json>[
              {
                'id': 'p0',
                'kind': 'receipt',
                'status': 'recorded',
                'method': 'cash',
                'reference': 'Desk receipt',
              },
            ],
            'allocations': <Json>[
              for (final id in ['first', 'second', 'other'])
                {
                  'id': id,
                  'kind': 'settle',
                  if (id == 'second') 'causedByPaymentId': 'p0',
                  'chargeId': id == 'other' ? 'c1' : 'c0',
                  'amount': 100,
                  'recordedAt': '2026-09-03T00:00:00Z',
                },
              {
                'id': 'reversal',
                'kind': 'reverse',
                'chargeId': 'c0',
                'amount': 100,
                'reversesAllocationId': 'first',
                'recordedAt': '2026-09-04T10:00:00Z',
              },
            ],
          }
          as T;
    }
    if (path.endsWith('preview-account-allocation')) {
      final amount = body['allocation']['targets']?[0]['amount'] ?? 400;
      return {
            'accountId': badPreview ? 'wrong' : 'a0',
            'availableBefore': 400,
            'availableAfter': 400 - amount,
            'allocations': <Json>[
              {'label': 'Example', 'chargeId': 'c0', 'amount': amount},
            ],
          }
          as T;
    }
    writes.add(body);
    await slow?.future;
    if (error != null) throw ApiError(error!, null);
    if (path.endsWith('record-payment')) {
      return {
            ...context,
            'id': body['id'],
            'accountId': 'a0',
            'currency': 'USD',
            'kind': 'receipt',
            'amount': body['amount'],
          }
          as T;
    }
    if (path.endsWith('student-charge')) return invoices.first as T;
    if (path.endsWith('reverse-allocation')) {
      return {'kind': 'reverse', 'accountId': 'a0', 'chargeId': 'c0'} as T;
    }
    if (path.endsWith('allocate-account-balance')) {
      return {'accountId': 'a0'} as T;
    }
    if (path.endsWith('request-document-issuance')) {
      return {...body, 'id': 'doc'} as T;
    }
    if (path.endsWith('request-document-issuance-batch')) {
      return {
            'items': [
              for (final row in body['items'])
                {
                  ...row as Json,
                  'status': row['sourceId'] == 'a50' ? 'denied' : 'requested',
                },
            ],
          }
          as T;
    }
    throw UnsupportedError(path);
  }

  ChargeController charge(WidgetTester tester) => tester
      .element(find.text('Accepted terms'))
      .levit
      .find<ChargeController>();
  T draftFor<T extends LevitController>(WidgetTester tester) =>
      tester.element(foreground(find.text('Back'))).levit.find<T>();
}

void main() {
  testWidgets(
    'applied payments and history exclude other charges, keep reversed rows and preserve tab query',
    (tester) async {
      final f = _Data();
      f.invoices.first.addAll({
        'adjustedAt': '2026-09-08T10:00:00Z',
        'adjustmentAmount': 50,
        'adjustmentReason': 'Adjustment note',
        'adjustedById': 'Finance team',
      });
      await f.open(tester, '$base/c0/payments?q=stay', narrow: true);
      final activity = tester
          .element(find.text('Request receipt'))
          .levit
          .find<ChargeActivityController>();
      expect(activity.data!.paid, 100);
      expect(activity.data!.entries, hasLength(2));
      expect(find.text('Reversed'), findsOneWidget);
      final active = activity.data!.entries.singleWhere(
        (r) => r['active'] == true,
      );
      await activity.receipt(active, 'en');
      expect(f.writes.single['sourceId'], 'p0');
      activity.owner.open(ChargeAction.unallocate);
      await tester.pumpAndSettle();
      f.draftFor<ChargeActionController>(tester).cancel();
      await tester.pumpAndSettle();
      expect(f.router.address.toString(), '$base/c0/payments?q=stay');
      f.list.view('c0', 'history');
      await tester.pumpAndSettle();
      final history = tester
          .element(find.text('Adjustment note'))
          .levit
          .find<ChargeActivityController>();
      expect(history.data!.events.map((e) => e['kind']), [
        'adjusted',
        'released',
        'allocated',
        'allocated',
        'assigned',
      ]);
      expect(history.data!.events.first['actor'], 'Finance team');
      expect(f.router.address.queryParameters['q'], 'stay');
      await f.close(tester);
    },
  );
  testWidgets(
    'charges before the first receipt show assignment and use canonical PDF source',
    (tester) async {
      final f = _Data();
      f.invoices.first.addAll({
        'allocatedAmount': 0,
        'accountId': null,
        'availableCredit': 0,
      });
      await f.open(tester, '$base/c0/history');
      final c = tester
          .element(find.text('Fee assigned'))
          .levit
          .find<ChargeActivityController>();
      expect(c.data!.events, hasLength(1));
      await c.owner.issue('fr');
      expect(f.writes.single['sourceId'], 'sya:one:s0:year:USD');
      c.owner.selectTab('payments');
      await tester.pumpAndSettle();
      expect(find.text('No allocations yet.'), findsOneWidget);
      expect(f.paths.where((p) => p.contains('settlement-history')), isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'targeted, account-only and FIFO respect the full student balance and preserve retries',
    (tester) async {
      final f = _Data();
      f.invoices.add({
        ...invoice(1),
        'studentId': 's0',
        'accountId': 'a0',
        'dueDate': '2026-01-01',
      });
      await f.open(tester, '$base/c0?modal=payment&q=retained', narrow: true);
      final c = f.draftFor<PaymentController>(tester);
      expect(c.ready, isTrue);
      expect(c.credit, 400);
      c.change('amount', '5.00');
      expect(c.ready, isFalse);
      c.change('target-c0', '4.01');
      c.toggle(c.debts.first);
      expect(c.credit, 0);
      expect(c.lines, hasLength(2));
      c.change('mode', 'fifo');
      expect(c.lines.single['chargeId'], 'c1');
      expect(c.lines.single['amount'], 900);
      c.change('mode', 'account_only');
      expect(c.credit, 900);
      c.change('date', '2026-02-29');
      expect(c.ready, isFalse);
      c.change('date', '2026-12-15');
      c.change('reference', ' test ');
      c.change('mode', 'targeted');
      f.error = 503;
      await c.submit();
      expect(c.issue, EntryIssue.uncertain);
      c.change('amount', '20.00');
      expect(c.received, 500);
      f.error = null;
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.first, f.writes.last);
      expect(f.writes.first['reference'], 'test');
      expect(f.writes.first['allocation']['targets'], [
        {'chargeId': 'c1', 'amount': 499},
        {'chargeId': 'c0', 'amount': 401},
      ]);
      expect(f.router.address.queryParameters, {'q': 'retained'});
      await f.close(tester);
    },
  );
  testWidgets(
    'record without allocation grant only credits the account, and exit protects notes',
    (tester) async {
      final f = _Data(grants: ['PAYMENT_READ', 'PAYMENT_RECORD']);
      await f.open(tester, '$base/c0?modal=payment');
      final c = f.draftFor<PaymentController>(tester);
      expect(c.mode, 'account_only');
      c.change('mode', 'fifo');
      expect(c.ready, isFalse);
      c.change('mode', 'account_only');
      c.change('notes', 'unsaved');
      c.cancel();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(c.active, isTrue);
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'allocation requires a matching preview, correct bounds and latest mode',
    (tester) async {
      final f = _Data()..badPreview = true;
      await f.open(tester, '$base/c0?modal=allocate', narrow: true);
      final c = f.draftFor<ChargeActionController>(tester);
      expect(c.failed, isTrue);
      expect(c.ready, isFalse);
      f.badPreview = false;
      await c.check();
      expect(c.ready, isTrue);
      c.change('amount', '4.01');
      expect(c.ready, isFalse);
      c.change('amount', '2.25');
      expect(c.preview, isNull);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(c.preview?['availableAfter'], 175);
      c.change('allocation', 'fifo');
      expect(c.ready, isFalse);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(c.ready, isTrue);
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.single['allocation'], {'mode': 'fifo'});
      await f.close(tester);
    },
  );
  testWidgets(
    'unapply excludes reversed and unrelated allocations, rejects foreign history',
    (tester) async {
      for (final bad in [true, false]) {
        final f = _Data()..wrongHistory = bad;
        await f.open(tester, '$base/c0?modal=unallocate');
        final c = f.draftFor<ChargeActionController>(tester);
        expect(c.ready, !bad);
        await c.submit();
        await tester.pumpAndSettle();
        if (bad) {
          expect(f.writes, isEmpty);
        } else {
          expect(f.writes.single, {'allocationId': 'second'});
        }
        await f.close(tester);
      }
    },
  );
  testWidgets(
    'charge reductions check limits and reasons, cancellation requires no payment',
    (tester) async {
      for (final mode in ['adjust', 'waive', 'cancel']) {
        final f = _Data();
        if (mode == 'cancel') f.invoices.first['allocatedAmount'] = 0;
        await f.open(tester, '$base/c0?modal=$mode', narrow: true);
        final c = f.draftFor<ChargeActionController>(tester);
        expect(c.ready, isFalse);
        c.change('reason', ' Test ');
        if (mode != 'cancel') {
          c.change('amount', '11.51');
          expect(c.ready, isFalse);
          c.change('amount', mode == 'waive' ? '' : '1.50');
        }
        await c.submit();
        await tester.pumpAndSettle();
        final body = f.writes.single;
        expect(body.containsKey('waiverAmount'), isFalse);
        expect(body['adjustmentAmount'], mode == 'adjust' ? 150 : null);
        expect(body['reason'], 'Test');
        expect(body['chargeId'], 'c0');
        await f.close(tester);
      }
    },
  );
  testWidgets('PDF request is scoped, retry-safe and one-shot', (tester) async {
    final f = _Data()..error = 503;
    await f.open(tester, '$base/c0');
    final c = f.charge(tester);
    await c.issue('fr');
    expect(c.invoice, InvoiceIssueState.failed);
    f.error = null;
    await c.issue('fr');
    await c.issue('fr');
    expect(f.writes, hasLength(2));
    expect(f.writes.first, f.writes.last);
    expect(f.writes.first['sourceId'], 'a0');
    expect(c.invoice, InvoiceIssueState.requested);
    await f.close(tester);
  });
  testWidgets('narrow billing keeps date fields inside one filter popup', (
    tester,
  ) async {
    final f = _Data();
    await f.open(tester, base, narrow: true);
    expect(find.text('Apply dates'), findsNothing);
    final trigger = find.text('Filter');
    await tester.ensureVisible(trigger);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(find.text('Apply dates'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await f.close(tester);
  });

  testWidgets(
    'student and fee filters, sorting, dates and return survive deep links',
    (tester) async {
      final f = _Data();
      await f.open(
        tester,
        '$base?student=s0&class=cl&fee=f1&status=partial&q=term&due=overdue',
      );
      expect(f.queries.single, {
        ...context,
        'studentId': 's0',
        'classGroupId': 'cl',
        'feeId': 'f1',
        'search': 'term',
        'status': 'partial',
        'due': 'overdue',
        'sort': 'dueDate',
        'direction': 'desc',
        'offset': 0,
        'limit': 50,
      });
      final c = f.list;
      c.sort('remaining');
      await tester.pumpAndSettle();
      expect(c.query['direction'], 'asc');
      c.start.text = '2026-02-29';
      c.dates();
      expect(c.invalid, isTrue);
      c.start.text = '2026-02-28';
      c.end.text = '2026-02-01';
      c.dates();
      expect(c.invalid, isTrue);
      c.end.text = '2026-03-01';
      c.dates();
      await tester.pumpAndSettle();
      expect(c.query['dueTo'], '2026-03-01');
      final before = c.query;
      c.view('c0');
      await tester.pumpAndSettle();
      final detail = f.charge(tester);
      expect(detail.installments.map((r) => r['paid']), [100, 0]);
      expect(detail.allowed(ChargeAction.allocate), isTrue);
      expect(detail.allowed(ChargeAction.cancel), isFalse);
      c.view();
      await tester.pumpAndSettle();
      expect(c.query, before);
      c.reset();
      await tester.pumpAndSettle();
      expect(c.count, 0);
      expect(c.query['search'], 'term');
      await f.close(tester);
    },
  );

  testWidgets(
    'pagination retains earlier results through failed fetch and exports all matching pages',
    (tester) async {
      final f = _Data()
        ..invoices.addAll(List.generate(103, (i) => invoice(i + 1)));
      await f.open(tester, base);
      final c = f.list;
      expect(c.hasMore, isTrue);
      f.failedOffset = 50;
      await c.more();
      expect(c.issue, BillingIssue.more);
      expect(c.data!.charges.rows, hasLength(50));
      f.failedOffset = null;
      await c.more();
      await c.more();
      expect(c.hasMore, isFalse);
      expect(c.data!.charges.rows, hasLength(104));
      expect(await c.service.all(c.query, () => true), hasLength(104));
      expect(f.queries.map((q) => q['offset']), [0, 50, 50, 100, 0, 100]);
      await f.close(tester);
    },
  );

  testWidgets(
    'reminders deduplicate, cap each batch at 50 and retain request IDs for retry',
    (tester) async {
      final f = _Data()
        ..invoices.addAll(List.generate(50, (i) => invoice(i + 1)))
        ..invoices.add({...invoice(0), 'id': 'duplicate-account'});
      await f.open(tester, base);
      final c = f.list;
      await c.prepare('fr');
      expect(c.recipients, 51);
      expect(f.queries.last['due'], 'overdue');
      expect(f.writes, isEmpty);
      f.error = 503;
      await c.confirm();
      expect(c.issue, BillingIssue.reminders);
      f.error = null;
      await c.confirm();
      expect(f.writes[0], f.writes[1]);
      expect(f.writes[1]['items'], hasLength(50));
      expect(f.writes[2]['items'], hasLength(1));
      expect(c.issued, (issued: 50, denied: 1));
      expect(c.recipients, 0);
      await f.close(tester);
    },
  );
  testWidgets(
    'only one in-flight confirmation and no second batch after scope loss',
    (tester) async {
      final f = _Data()
        ..slow = Completer<void>()
        ..invoices.addAll(List.generate(50, (i) => invoice(i + 1)));
      await f.open(tester, base);
      await f.list.prepare('en');
      final first = f.list.confirm(), second = f.list.confirm();
      await tester.pump();
      expect(f.writes, hasLength(1));
      f.session.active = null;
      f.slow!.complete();
      await Future.wait([first, second]);
      expect(f.writes, hasLength(1));
      expect(f.list.issued, isNull);
      await f.close(tester);
    },
  );
  testWidgets(
    'read-only cashier can still see a charge after a catalog denial',
    (tester) async {
      final f = _Data(grants: ['PAYMENT_READ'])..deniedCatalog = true;
      await f.open(tester, '$base?modal=assign-fee', narrow: true);
      expect(f.list.canAssign, isFalse);
      expect(f.list.data!.charges.total, 1);
      f.list.close();
      await tester.pumpAndSettle();
      f.list.view('c0');
      await tester.pumpAndSettle();
      final c = f.charge(tester);
      expect(ChargeAction.values.where(c.allowed), isEmpty);
      c.toggleTerms();
      await tester.pumpAndSettle();
      expect(find.textContaining('Assigned on'), findsOneWidget);
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets('cross-school, year, currency and duplicate records rejected', (
    tester,
  ) async {
    for (final key in [...context.keys, 'currency', 'duplicate']) {
      final f = _Data();
      if (key == 'duplicate') {
        f.invoices.add(invoice(0));
      } else {
        f.invoices.first[key] = 'other';
      }
      await f.open(tester, base);
      expect(f.list.data, isNull);
      await f.close(tester);
    }
  });
}
