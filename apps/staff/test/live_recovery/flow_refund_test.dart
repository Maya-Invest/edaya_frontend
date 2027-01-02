import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../live/flow.dart';
import '../live/server.dart';
import '../support.dart';
import 'interrupt.dart';

void main() {
  flow('a lost refund of all the credit remains reachable on an empty account', (f) async {
    const student = 'ci-s1';
    const route = '/finance/payment?do=refund&on=$student';
    Future<int> credit() async {
      final summary = await f.client.runQuery('get-student-finance-summary', {
        'studentId': student,
        'academicYearId': f.work.yearId,
      });
      return summary.obj('available').i('amount');
    }

    Future<List<Json>> refunds() async {
      final page = await f.client.runQuery('get-finance-payments-page', {
        ...f.work.financeScope,
        'studentId': student,
      });
      return page.list('rows').where((r) => r['kind'] == 'disbursement').toList();
    }

    final prior = (await refunds()).map((r) => r.id).toSet();
    final before = await credit();
    expect(before, greaterThan(0));
    final interrupted = DropReceipt('refund-available-balance');
    addTearDown(interrupted.close);
    await f.become(
      'p.gbe',
      client: AuthClient(baseUrl: api, client: interrupted),
    );
    await f.open(route);
    await f.see('Record the refund');
    await tap(f.tester, find.widgetWithText(FilledButton, 'Record the refund'));
    await f.see('may or may not be saved');
    await f.become('p.gbe');
    expect(await credit(), 0);
    await f.open(route);
    await f.see('Check payment');
    await f.send('Check payment');
    final refund = (await refunds()).where((r) => !prior.contains(r.id)).single;
    expect(refund['amount'], before);
    expect(await credit(), 0);
  });
}
