import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import 'package:edaya_staff/features/money/payment_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../live/flow.dart';
import '../live/server.dart';
import '../support.dart';

/// Interrupt before delivery, deny the first reconciliation read, then let
/// the cashier look up the payment and deliberately send the exact command.
class _Interrupt extends http.BaseClient {
  final _http = http.Client();
  _Interrupt(this.payments, {required this.denyFirst});
  final List<Json> payments;
  final bool denyFirst;
  int checks = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is http.Request) {
      if (request.url.path.endsWith('/record-payment')) {
        payments.add(jsonDecode(request.body) as Json);
        if (payments.length == 1) throw http.ClientException('Offline');
      }
      if (request.url.path.endsWith('/get-finance-payments-page') &&
          (jsonDecode(request.body) as Json).containsKey('paymentId')) {
        checks++;
        if (denyFirst && checks == 1) {
          return http.StreamedResponse(
            Stream.value(utf8.encode('{"code":"forbidden"}')),
            403,
            headers: {'content-type': 'application/json'},
          );
        }
      }
    }
    return _http.send(request);
  }

  @override
  void close() => _http.close();
}

void main() {
  flow('an absent payment needs explicit retry after an interrupted submission', (f) async {
    const bill = 'ci-svc-s4-transport';
    const record = 'Record the payment';
    const check = 'Check payment';
    const retry = 'Retry payment';
    final payments = <Json>[];
    Future<void> cashier(_Interrupt link) async {
      addTearDown(link.close);
      await f.become(
        'p.gbe',
        client: AuthClient(baseUrl: api, client: link),
      );
    }

    await cashier(_Interrupt(payments, denyFirst: true));
    await f.open('/finance/billing/$bill');
    await f.press('Record a payment');
    final edit = f.address;
    // Untouched values include both the payment and its full allocation.
    await tap(f.tester, find.widgetWithText(FilledButton, record));
    await f.see(check);
    final original = payments.single;
    expect(original['amount'], 75000);
    expect(original.obj('allocation').list('targets').single['chargeId'], bill);
    expect(original.id, isNotEmpty);
    expect(find.byType(MoneyEntry), findsNothing);
    await tap(f.tester, find.widgetWithText(FilledButton, check));
    await f.see('Your access does not allow this');
    expect(find.text(retry), findsNothing);
    expect(payments, hasLength(1));
    await f.press('Cancel');

    await f.become('a.kone');
    await f.open(edit);
    await f.see(record);
    expect(find.text(check), findsNothing);
    final second = _Interrupt(payments, denyFirst: false);
    await cashier(second);
    await f.open(edit);
    await f.see(check);
    await f.send(check);
    await f.see(retry);
    expect(payments, hasLength(1));
    await f.send(retry);
    expect(second.checks, greaterThanOrEqualTo(2));
    expect(payments, [original, original]);
    final page = await f.client.runQuery('get-finance-payments-page', {
      ...f.work.financeScope,
      'studentId': 'ci-s4',
    });
    expect(page.list('rows').single.id, original.id);
  });
}
