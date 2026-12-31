import 'package:edaya_staff_next/features/money/payment_form.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

const _student = 'ci-s22';

void main() {
  flow('a fee is created, billed, paid, reversed, waived and refunded', (f) async {
    Future<Json> summary() => f.client.runQuery('get-student-finance-summary', {
      'studentId': _student,
      'academicYearId': f.work.yearId,
    });
    Future<int> credit() async => (await summary()).obj('available').i('amount');

    await f.open('/finance/fees?do=new');
    await f.fill({'name': 'Sortie ${f.mark}', 'due': '2027-02-01'});
    await f.typeIn<MoneyEntry>(['12000']);
    await f.send('Create the fee');
    await f.open('/finance/fees?q=${f.mark}');
    await f.press('Sortie ${f.mark}');
    final fee = f.id;

    await f.open('/finance/billing?do=new');
    await f.fill({'fee': 'Sortie ${f.mark}'});
    await f.fill({'students': 'Aka'});
    await f.send('Create the bills');
    Future<Json> bill() async => (await f.client.runQuery('get-finance-billing-page', {
      ...f.work.financeScope,
      'studentId': _student,
      'serviceId': fee,
      'offset': 0,
      'limit': 10,
    })).list('rows').firstWhere((r) => r.s('label').contains(f.mark) || '$r'.contains(fee));
    final before = await bill();
    expect(before.i('remaining'), 12000);
    final page = '/finance/billing/${before.id}';

    // Paid in full from the bill itself, then taken back.
    await f.open(page);
    await f.press('Record a payment');
    await f.fill({'reference': 'R${f.mark}'});
    await f.send('Record the payment');
    expect((await bill()).i('remaining'), 0);
    final paid = (await f.client.runQuery('get-finance-payments-page', {
      ...f.work.financeScope,
      'studentId': _student,
      'offset': 0,
      'limit': 50,
    })).list('rows').firstWhere((r) => r['reference'] == 'R${f.mark}');
    await f.open('/finance/payment/${paid.id}?do=reverse');
    await f.send('Reverse the payment');
    expect((await bill()).i('remaining'), 12000);

    // Part of it is waived, the rest cancelled.
    await f.open('$page?do=waive');
    await f.typeIn<MoneyEntry>(['2000']);
    await f.fill({'reason': 'Bourse'});
    await f.send('Grant the waiver');
    expect((await bill()).i('remaining'), 10000);

    // Money kept as credit, then given back.
    final held = await credit();
    await f.open('/finance/payment?do=new&on=$_student');
    await f.typeIn<MoneyEntry>(['5000']);
    await f.press('Credit only');
    await f.send('Record the payment');
    expect(await credit(), held + 5000);
    await f.open('/finance/payment?do=refund');
    await f.press('Fanta Aka');
    await f.typeIn<MoneyEntry>(['5000']);
    await f.send('Record the refund');
    expect(await credit(), held);
  });
}
