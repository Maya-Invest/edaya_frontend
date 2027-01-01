import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import 'package:edaya_staff/features/money/payment_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support.dart';
import 'flow.dart';
import 'server.dart';

/// Lose only the answer. Rust has finished processing the real payment.
class _DropReceipt extends http.BaseClient {
  final _http = http.Client();
  bool _dropped = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _http.send(request);
    if (!_dropped &&
        request.url.path == '/core/commands/record-payment' &&
        response.statusCode >= 200 &&
        response.statusCode < 300) {
      await response.stream.drain<void>();
      _dropped = true;
      throw http.ClientException('Connection interrupted');
    }
    return response;
  }

  @override
  void close() => _http.close();
}

void main() {
  flow('reopening a lost payment reconciles it once and permits a new instalment', (f) async {
    const student = 'ci-s4';
    const bill = 'ci-svc-s4-transport';
    const record = 'Record the payment';
    final scope = {'studentId': student, 'academicYearId': f.work.yearId};

    Future<Set<String>> ledger(int count, int due) async {
      final summary = await f.client.runQuery('get-student-finance-summary', scope);
      expect(summary.obj('outstanding'), {'amount': due, 'currency': 'XOF'});
      final payments = await f.client.runQuery('get-finance-payments-page', {
        ...f.work.financeScope,
        ...scope,
      });
      expect(payments['total'], count);
      final ids = <String>{};
      for (final payment in payments.list('rows')) {
        expect(payment['method'], 'cash');
        expect(payment['amount'], 25000);
        expect(payment['kind'], 'receipt');
        expect(payment['status'], 'recorded');
        ids.add(payment.id);
      }
      expect(ids, hasLength(count));
      // The first payment opens this student's account.
      if (count == 0) return ids;
      final history = await f.client.runQuery('get-payment-settlement-history', {
        'accountId': summary['accountId'],
      });
      final allocations = history.list('allocations');
      expect(allocations.map((a) => a['causedByPaymentId']), unorderedEquals(ids));
      for (final allocation in allocations) {
        expect(allocation['chargeId'], bill);
        expect(allocation['amount'], 25000);
        expect(allocation['kind'], 'settle');
      }
      return ids;
    }

    Future<void> instalment() async {
      await f.open('/finance/billing/$bill');
      await f.press('Record a payment');
      await f.typeIn<MoneyEntry>(['25000', '25000']);
    }

    await ledger(0, 75000);
    final interrupted = _DropReceipt();
    addTearDown(interrupted.close);
    await f.become(
      'p.gbe',
      client: AuthClient(baseUrl: api, client: interrupted),
    );
    await instalment();
    final edit = f.address;
    await tap(f.tester, find.widgetWithText(FilledButton, record));
    await f.see('may or may not be saved');

    await f.become('p.gbe');
    final first = (await ledger(1, 50000)).single;
    await f.open(edit);
    await f.see('We kept what you had typed');
    await f.send(record);
    expect(await ledger(1, 50000), {first});

    await f.open('/finance/payment/$first');
    await f.press('Receipt');
    final receipts = await f.until(() async {
      final response = await f.client.requestRoute<Object?>(
        'POST',
        '/core/queries/list-document-issuances',
        body: {...scope, 'templateKey': 'receipt.v1'},
      );
      return rows(response is Map ? response['items'] : response);
    }, (docs) => docs.any((doc) => doc['status'] == 'ready'));
    expect(receipts.single['sourceId'], first);
    expect(receipts.single.opt('artifactAttachmentId'), isNotNull);
    expect(receipts.single.opt('number'), isNotNull);
    await instalment();
    await f.send(record);
    expect(await ledger(2, 25000), contains(first));
  });
}
