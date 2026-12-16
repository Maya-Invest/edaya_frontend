import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/billing/finance_editor.dart';
import 'package:edaya_staff/features/billing/payment_controller.dart';
import 'package:edaya_staff/features/payment_ledger/ledger_controller.dart';
import 'package:edaya_staff/features/payment_ledger/ledger_page.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';
import 'support/finance_fixture.dart';

const path = '/finance/payment';
const context = {'schoolId': 'one', 'academicYearId': 'year'};
const account = {
  'accountId': 'a',
  'studentId': 's',
  'currency': 'USD',
  'academicYearId': 'year',
};
Json receipt(int i) => {
  ...context,
  ...account,
  'id': 'p$i',
  'amount': 1500,
  'classId': 'cl',
  'studentName': 'Al Student',
  'kind': 'receipt',
  'status': 'recorded',
  'method': 'cash',
  'paymentDate': '2026-10-03T00:00:00Z',
  'hasActiveAllocations': true,
  'reference': 'Ref $i',
  'recordedById': 'Staff 1',
};

class _Ledger extends FinanceFixture<LedgerController> {
  _Ledger({
    super.grants = const [
      'PAYMENT_READ',
      'PAYMENT_RECORD',
      'PAYMENT_REVERSE',
      'PAYMENT_ALLOCATE',
      'STUDENT_READ',
    ],
  });
  final payments = [receipt(0)];
  int available = 400;
  int? failOffset;
  final queries = <Json>[];
  @override
  Widget buildPage(Workspace work) => LedgerPage(work);
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    if (path.startsWith('/core/directory/students')) {
      return {
            'total': 2,
            'rows': <Json>[
              {
                'id': 's',
                'firstName': 'Al',
                'lastName': 'Student',
                'classId': 'cl',
              },
              {
                'id': 't',
                'firstName': 'Bo',
                'lastName': 'Student',
                'classId': 'cl',
              },
            ],
          }
          as T;
    }
    final body = options!.body as Json;
    if (path.endsWith('get-finance-payments-page')) {
      queries.add(body);
      if (failOffset == body['offset']) throw ApiError(503, null);
      final list = payments.where(
        (p) => body['paymentId'] == null || body['paymentId'] == p['id'],
      );
      return {
            'rows': list.skip(body['offset']).take(body['limit']).toList(),
            'total': list.length,
          }
          as T;
    }
    if (path.endsWith('get-finance-billing-page')) {
      return {'rows': <Json>[], 'total': 0} as T;
    }
    if (path.endsWith('get-student-finance-summary')) {
      return {
            ...account,
            'available': {'amount': available, 'currency': 'USD'},
          }
          as T;
    }
    if (path.endsWith('student-year-accounts/list')) {
      return <Json>[
            {
              ...context,
              'id': 'a',
              'studentId': 's',
              'currency': 'USD',
              'availableBalance': available,
            },
            {
              ...context,
              'id': 'b',
              'studentId': 't',
              'currency': 'USD',
              'availableBalance': 0,
            },
          ]
          as T;
    }
    if (path.endsWith('get-payment-settlement-history')) {
      return {
            ...account,
            'allocations': <Json>[
              for (final id in ['live', 'undone', 'other'])
                {
                  'id': id,
                  'kind': 'settle',
                  'chargeId': 'c',
                  'amount': 1100,
                  'causedByPaymentId': id == 'other' ? 'p1' : 'p0',
                },
              {
                'id': 'r',
                'kind': 'reverse',
                'reversesAllocationId': 'undone',
                'chargeId': 'c',
                'amount': 1100,
              },
            ],
          }
          as T;
    }
    writes.add(body);
    await slow?.future;
    if (error != null) throw ApiError(error!, null);
    if (path.endsWith('request-document-issuance')) {
      return {...body, 'id': 'doc'} as T;
    }
    if (path.endsWith('reverse-payment')) {
      return {...payments.first, 'status': 'reversed'} as T;
    }
    if (path.endsWith('refund-available-balance') ||
        path.endsWith('record-payment')) {
      return {
            ...context,
            ...account,
            ...body,
            'kind': path.endsWith('record-payment')
                ? 'receipt'
                : 'disbursement',
          }
          as T;
    }
    throw UnsupportedError(path);
  }

  T draft<T extends LevitController>(WidgetTester tester) =>
      tester.element(foreground(find.text('Back'))).levit.find<T>();
}

void main() {
  testWidgets('filters, expansion, retries and complete export pagination', (
    tester,
  ) async {
    final f = _Ledger()
      ..payments.addAll(List.generate(100, (i) => receipt(i + 1)));
    await f.open(tester, '$path?q=Ref&status=recorded&class=cl');
    final c = f.list;
    expect(c.query, {
      'search': 'Ref',
      'status': 'recorded',
      'classGroupId': 'cl',
    });
    c.toggle('p0');
    await tester.pumpAndSettle();
    expect(find.text('Ref 0'), findsOneWidget);
    f.failOffset = 50;
    await c.more();
    expect(c.notice, LedgerNotice.more);
    expect(c.data!.rows.length, 50);
    f.failOffset = null;
    await c.more();
    await c.more();
    expect(c.hasMore, isFalse);
    expect(await c.service.all(c.query, () => true), hasLength(101));
    expect(f.queries.map((r) => r['offset']), [0, 50, 50, 100, 0, 100]);
    c.reset();
    await tester.pumpAndSettle();
    expect(c.query, {'search': 'Ref'});
    await f.close(tester);
  });
  testWidgets(
    'receipt documents require recorded status and active allocations and reuse IDs',
    (tester) async {
      final f = _Ledger(grants: ['PAYMENT_READ']);
      await f.open(tester, path, narrow: true);
      final c = f.list;
      final first = c.data!.rows.first;
      expect(c.documents({...first, 'status': 'reversed'}), isEmpty);
      expect(c.documents({...first, 'kind': 'disbursement'}), isEmpty);
      expect(c.documents({...first, 'hasActiveAllocations': false}), [
        'receipt.v1',
      ]);
      expect(c.documents(first), ['receipt.v1', 'settlement-quittance.v1']);
      c.toggle(first['id']);
      await tester.pumpAndSettle();
      expect(find.text('Reverse payment'), findsNothing);
      f.error = 503;
      await c.issue(first, 'receipt.v1', 'en');
      expect(c.notice, LedgerNotice.document);
      f.error = null;
      await c.issue(first, 'receipt.v1', 'en');
      await c.issue(first, 'receipt.v1', 'en');
      expect(f.writes, hasLength(2));
      expect(f.writes.first, f.writes.last);
      expect(c.requested(first, 'receipt.v1'), isTrue);
      await f.close(tester);
    },
  );
  testWidgets(
    'direct receipt reversal checks available funds, requires explicit release and targets only its own live allocation',
    (tester) async {
      final f = _Ledger();
      await f.open(
        tester,
        '$path?modal=reverse&modalTarget=p0&q=ref',
        narrow: true,
      );
      final c = f.draft<ReverseController>(tester);
      expect(c.ready, isFalse);
      expect(c.applied, 1100);
      c.change('release', 'yes');
      expect(c.after, 0);
      expect(c.ready, isTrue);
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.single, {
        'paymentId': 'p0',
        'reverseAllocationIds': ['live'],
      });
      expect(f.router.address.queryParameters, {'q': 'ref'});
      await f.close(tester);
    },
  );
  testWidgets(
    'no release permission, no ID, denied actor and reversed receipt block reversal',
    (tester) async {
      for (final scenario in ['limited', 'missing', 'denied', 'reversed']) {
        final f = _Ledger(
          grants: ['PAYMENT_READ', if (scenario != 'denied') 'PAYMENT_REVERSE'],
        );
        if (scenario == 'reversed') f.payments.first['status'] = 'reversed';
        await f.open(
          tester,
          '$path?modal=reverse${scenario == 'missing' ? '' : '&modalTarget=p0'}',
        );
        if (scenario == 'limited') {
          final c = f.draft<ReverseController>(tester);
          c.change('release', 'yes');
          expect(c.release, isFalse);
          expect(c.ready, isFalse);
          await c.submit();
        } else {
          expect(find.text('Confirm reversal'), findsNothing);
        }
        expect(f.writes, isEmpty);
        await f.close(tester);
      }
    },
  );
  testWidgets(
    'refund selection and amount respect positive credit, currency and retry identity',
    (tester) async {
      final f = _Ledger();
      await f.open(tester, '$path?modal=refund', narrow: true);
      final picker = tester
          .element(foreground(find.byType(DeskSearchField)))
          .levit
          .find<PayeeController>();
      expect(picker.matches, hasLength(1));
      picker.choose(picker.matches.first);
      await tester.pumpAndSettle();
      final c = f.draft<PaymentController>(tester);
      expect(c.refund, isTrue);
      expect(c.received, 400);
      c.change('amount', '4.01');
      expect(c.ready, isFalse);
      c.change('amount', '1.99');
      expect(c.credit, 201);
      f.error = 503;
      await c.submit();
      expect(c.issue, EntryIssue.uncertain);
      f.error = null;
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.first, f.writes.last);
      expect(f.writes.first['amount'], 199);
      expect(f.writes.first['accountId'], 'a');
      expect(f.writes.first.containsKey('allocation'), isFalse);
      expect(f.router.address.hasQuery, isFalse);
      await f.close(tester);
    },
  );
  testWidgets(
    'student selection, no unpaid charges means credit only, a stale response cannot navigate',
    (tester) async {
      final f = _Ledger()..slow = Completer<void>();
      await f.open(tester, '$path?modal=payment');
      final picker = tester
          .element(foreground(find.byType(DeskSearchField)))
          .levit
          .find<PayeeController>();
      picker.type('Al');
      expect(picker.matches, hasLength(1));
      picker.choose(picker.matches.single);
      await tester.pumpAndSettle();
      final c = f.draft<PaymentController>(tester);
      c.change('amount', '3.51');
      expect(c.mode, 'account_only');
      final first = c.submit(), again = c.submit();
      await tester.pump();
      expect(f.writes, hasLength(1));
      expect(f.writes.single['amount'], 351);
      f.session.active = null;
      f.slow!.complete();
      await Future.wait([first, again]);
      expect(f.router.address.queryParameters['modal'], 'payment');
      await f.close(tester);
    },
  );
}
