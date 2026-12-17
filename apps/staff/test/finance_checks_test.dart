import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/finance_checks/finance_checks_controller.dart';
import 'package:edaya_staff/features/finance_checks/finance_checks_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/finance_fixture.dart';

const base = '/configuration/tools/finance-checks';

class _Checks extends FinanceFixture<FinanceChecksController> {
  _Checks({
    super.grants = const ['FINANCIAL_REPORT_READ', 'OVERDUE_BALANCE_READ'],
  });
  final result = <String, dynamic>{
    'schoolId': 'one',
    'academicYearId': 'year',
    'balanced': false,
    'accounts': <Json>[
      {
        'accountId': 'a-1',
        'studentId': 'Al',
        'projectedAvailable': 75,
        'entrySum': 75,
        'difference': 0,
      },
    ],
    'charges': <Json>[
      {
        'chargeId': 'c-1',
        'studentId': 'Bo',
        'projectedAllocated': 100,
        'settlement': 125,
        'difference': -25,
      },
    ],
  };
  @override
  Widget buildPage(Workspace work) => FinanceChecksPage(work);
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    if (!path.endsWith('/queries/get-finance-reconciliation')) {
      throw UnsupportedError(path);
    }
    expectSync(options!.body, {'schoolId': 'one', 'academicYearId': 'year'});
    await slow?.future;
    if (error != null) throw ApiError(error!, null);
    return result as T;
  }
}

void main() {
  testWidgets(
    'report alias retains repeated query fields and export contains both kinds in minor units',
    (tester) async {
      final f = _Checks();
      await f.open(
        tester,
        '/finance/reconciliation?status=all&view=a&view=b&modal=reverse',
        narrow: true,
      );
      expect(f.router.address.path, base);
      expect(f.router.address.queryParametersAll['view'], ['a', 'b']);
      expect(f.router.address.queryParameters['modal'], 'reverse');
      expect(f.paths, hasLength(1));
      final c = f.list;
      expect(c.matched.single.id, 'c-1');
      expect(c.matched.single.difference, -25);
      c.toggle();
      expect(c.matched, hasLength(2));
      c.type('AL');
      expect(c.matched.single.id, 'a-1');
      c.filter('charges');
      expect(c.matched, isEmpty);
      expect(c.csv, [
        ['kind', 'id', 'studentId', 'projected', 'actual', 'difference'],
        ['account', 'a-1', 'Al', 75, 75, 0],
        ['charge', 'c-1', 'Bo', 100, 125, -25],
      ]);
      await f.close(tester);
    },
  );
  testWidgets(
    'balanced, empty, invalid totals and stale responses are distinct',
    (tester) async {
      final f = _Checks(grants: ['FINANCIAL_REPORT_READ']);
      f.result['charges'] = <Json>[];
      await f.open(tester, base);
      expect(f.list.data, isNull);
      f.result['balanced'] = true;
      await f.list.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Ledger balanced'), findsOneWidget);
      expect(find.text('Your access covers accounts only.'), findsOneWidget);
      f.result['accounts'] = <Json>[];
      await f.list.refresh();
      await tester.pumpAndSettle();
      expect(find.text('No ledger activity to check.'), findsOneWidget);
      f.slow = Completer<void>();
      final pending = f.list.refresh();
      await tester.pump();
      f.session.active = null;
      f.slow!.complete();
      await pending;
      expect(f.list.data, isNull);
      await f.close(tester);
    },
  );
  testWidgets(
    'reject wrong school, year, inconsistent differences and repeated records',
    (tester) async {
      for (final key in ['schoolId', 'academicYearId', 'amount', 'duplicate']) {
        final f = _Checks();
        if (key == 'amount') {
          f.result['charges'][0]['difference'] = 1;
        } else if (key == 'duplicate') {
          f.result['accounts'].add(f.result['accounts'][0]);
        } else {
          f.result[key] = 'bad';
        }
        await f.open(tester, base);
        expect(f.list.data, isNull);
        await f.close(tester);
      }
    },
  );
  test('report requires a school-level grant before any read', () {
    for (final scoped in [true, false]) {
      final f = _Checks(grants: [if (scoped) 'FINANCIAL_REPORT_READ']);
      final work = f.work(narrow: scoped);
      expect(FinanceChecksController.allowed(work), isFalse);
    }
  });
  testWidgets('denial, retry and paging do not truncate the report export', (
    tester,
  ) async {
    final f = _Checks()..error = 403;
    final Json row = f.result['accounts'].first;
    f.result['accounts'] = <Json>[
      for (var i = 0; i < 36; i++) {...row, 'accountId': 'a-$i'},
    ];
    await f.open(tester, base);
    expect(f.list.denied, isTrue);
    expect(f.list.data, isNull);
    f.error = 503;
    await f.list.refresh();
    f.error = null;
    await f.list.retry();
    f.list.toggle();
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNothing);
    expect(find.text('Show more'), findsOneWidget);
    expect(find.text('a-35'), findsNothing);
    expect(f.list.csv, hasLength(38));
    f.list.more();
    await tester.pumpAndSettle();
    expect(find.text('a-35'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    await f.close(tester);
  });
}
