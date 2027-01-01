import 'package:edaya_staff/core/browser_stub.dart';
import 'package:edaya_staff/core/errors.dart';
import 'package:edaya_staff/core/scope.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:edaya_staff/core/storage.dart';
import 'package:edaya_staff/features/money/accounts.dart';
import 'package:edaya_staff/features/money/payment_recovery.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'recorded/tape.dart';
import 'support.dart';

const student = 'ci-s6';
const draft = 'payment:ci-s6:meals';
const body = {
  'id': 'ci-pay-s6-5',
  'studentId': student,
  'academicYearId': '2025-ci',
  'amount': 18000,
  'paymentDate': '2027-02-01',
  'method': 'cash',
  'allocation': {
    'mode': 'targeted',
    'targets': [
      {'chargeId': 'meals', 'amount': 18000},
    ],
  },
};
String english(String en, String fr) => en;
Future<Session> admit(WidgetTester tester, Tape tape) async {
  final session = await openApp(tester, '/finance/payment', session: tape.session);
  await idle(tester);
  expect(session.work, isNotNull);
  return session;
}

PaymentRecovery recover(Session session) => PaymentRecovery(session.desk, student, 'ci-6a');
Future<void> interrupt(Session session, Tape tape) async {
  tape.onCommand = (_) async => throw http.ClientException('Offline');
  await expectLater(recover(session).submit(session, draft, body, english), throwsA(anything));
  expect(tape.sent.single.body, body);
}

void main() {
  setUp(clearStorage);
  testWidgets('lost answers stay private when scope or permission changes', (tester) async {
    final first = Tape('a.kone');
    final session = await admit(tester, first);
    await interrupt(session, first);
    final w = session.desk;
    Workspace changed({String? school, String? actor, String? year}) => Workspace(
      Membership({
        'schoolId': school ?? w.schoolId,
        'actorId': actor ?? w.member.actor,
        'schoolName': 'School',
      }),
      w.catalog,
      {'id': year ?? w.yearId},
      w.grants,
      w.client,
      w.account,
      w.members,
    );
    for (final other in [
      changed(school: 'other'),
      changed(year: 'next'),
      changed(actor: 'other'),
    ]) {
      expect(hasPendingPayment(other, student), isFalse);
    }
    expect(hasPendingPayment(w, 'ci-s1'), isFalse);
    expect(hasPendingPayment(w, student, refund: true), isFalse);
    for (final permission in ['PAYMENT_READ', 'PAYMENT_RECORD', 'PAYMENT_ALLOCATE']) {
      final restricted = Tape(
        'a.kone',
        alter: (path, _, answer) {
          if (path.endsWith('/effective-grants')) {
            final grants = answer as Json;
            return {
              ...grants,
              'grants': grants.list('grants').where((g) => g['permission'] != permission).toList(),
            };
          }
          if (path.endsWith('/get-finance-payments-page')) return {'rows': [], 'total': 0};
          return null;
        },
      );
      final active = await admit(tester, restricted);
      final payment = recover(active);
      if (permission != 'PAYMENT_ALLOCATE') {
        expect(() => payment.read(active, draft), throwsA(isA<Stopped>()));
      }
      await expectLater(
        payment.reconcile(active, draft, body, english, retry: true),
        throwsA(isA<Refusal>()),
      );
      expect(restricted.sent, isEmpty);
    }
    final restored = await admit(tester, Tape('a.kone'));
    expect(recover(restored).read(restored, draft), body);
  });

  testWidgets('an unrelated or incomplete ledger page cannot authorize retry', (tester) async {
    final tape = Tape('a.kone');
    final session = await admit(tester, tape);
    await interrupt(session, tape);
    for (final invalid in [
      {'rows': []},
      {'total': 0},
      {
        'total': 1,
        'rows': [
          {'id': 'other'},
        ],
      },
    ]) {
      tape.alter = (path, _, __) => path.endsWith('/get-finance-payments-page') ? invalid : null;
      final payment = recover(session);
      await expectLater(
        payment.reconcile(session, draft, body, english, retry: true),
        throwsA(isA<FormatException>()),
      );
      expect(payment.read(session, draft), body);
      expect(tape.sent, hasLength(1));
    }
  });

  testWidgets('a pre-upgrade sent marker allows lookup without sending an ordinary draft', (
    tester,
  ) async {
    final tape = Tape('a.kone');
    final session = await admit(tester, tape);
    final recovery = recover(session);
    TabDrafts(session).write(draft, {PanelForm.identity: body.id, 'amount': '18000'});
    expect(recovery.read(session, draft), isNull);
    rememberInTab('payment-sent-${body.id}', '1');
    final marked = recovery.read(session, draft)!;
    expect(await recovery.reconcile(session, draft, marked, english, retry: false), isTrue);
    expect(recovery.read(session, draft), isNull);
    expect(TabDrafts(session).read(draft), isNull);
    expect(tape.sent, isEmpty);
  });
}
