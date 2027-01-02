import 'dart:convert';
import 'dart:math';

import 'package:edaya_workbench/edaya_workbench.dart' show PanelForm;

import '../../core/book.dart';
import '../../core/browser.dart' as browser;
import '../../core/errors.dart';
import '../../core/money.dart';
import '../../core/scope.dart';
import '../../core/storage.dart';

/// What the money pages read, and the sums they work out before sending.

const paymentMethods = ['cash', 'mobile_money', 'bank_transfer', 'card', 'other'];

String methodName(String? method, Translate t) => switch (method) {
  'cash' => t('Cash', 'Espèces'),
  'card' => t('Card', 'Carte'),
  'bank_transfer' => t('Bank transfer', 'Virement'),
  'mobile_money' => t('Mobile money', 'Mobile money'),
  'other' => t('Other', 'Autre'),
  _ => method ?? '—',
};

FinanceAmount schoolMoney(Workspace work) => FinanceAmount(work.currency ?? '');

bool moneyRight(Workspace work, String permission, Json row) =>
    work.forStudent(permission, row.s('studentId'), row.opt('classId'));

/// Every bill that fits [query], in as many reads as it takes.
Future<List<Json>> allCharges(Workspace work, Json query) async {
  final found = <Json>[];
  while (true) {
    final page = await work.client.runQuery('get-finance-billing-page', {
      ...work.financeScope,
      ...query,
      'offset': found.length,
      'limit': 100,
    });
    final part = page.list('rows');
    found.addAll(part);
    if (part.isEmpty || found.length >= page.i('total')) return found;
  }
}

Future<Json?> findPayment(Workspace work, String id) async {
  final page = await work.client.runQuery('get-finance-payments-page', {
    ...work.financeScope,
    'paymentId': id,
    'offset': 0,
    'limit': 1,
  });
  if (page['rows'] is! List) throw const FormatException();
  final rows = page.list('rows');
  if (rows.isEmpty && page['total'] == 0) return null;
  if (rows.length != 1 || rows.single.id != id || page['total'] != 1) {
    throw const FormatException();
  }
  return rows.single;
}

/// The bills money was used for and not taken back since.
List<Json> activeAllocations(Json history, {String? chargeId, String? paymentId}) {
  final entries = history.list('allocations');
  final reversed = {for (final e in entries) ?e.opt('reversesAllocationId')};
  return [
    for (final e in entries)
      if (e['kind'] == 'settle' &&
          !reversed.contains(e.id) &&
          (chargeId == null || e['chargeId'] == chargeId) &&
          (paymentId == null || e['causedByPaymentId'] == paymentId))
        e,
  ];
}

Future<Json> accountHistory(Workspace work, String accountId) =>
    work.client.runQuery('get-payment-settlement-history', {'accountId': accountId});

int total(Iterable<Json> rows, [String field = 'amount']) =>
    rows.fold(0, (sum, row) => sum + row.i(field));

/// A student's money this year, as a payment form needs it.
class StudentAccount {
  const StudentAccount({
    required this.studentId,
    required this.name,
    required this.classId,
    required this.accountId,
    required this.available,
    required this.debts,
  });

  final String studentId, name;
  final String? classId, accountId;

  /// Credit in minor units.
  final int available;

  /// Unpaid bills, the earliest due first.
  final List<Json> debts;

  int get due => total(debts, 'remaining');
  int get late => total(debts, 'overdue');

  static Future<StudentAccount> load(
    Workspace work,
    String studentId, {
    String? name,
    String? classId,
  }) async {
    final (debts, summary) = await (
      allCharges(work, {'studentId': studentId, 'due': 'outstanding'}),
      work.client.runQuery('get-student-finance-summary', {
        'studentId': studentId,
        'academicYearId': work.yearId,
      }),
    ).wait;
    debts.sort((a, b) {
      const far = '9999-12-31';
      for (final key in const ['dueDate', 'createdAt', 'id']) {
        final order = (a.opt(key) ?? far).compareTo(b.opt(key) ?? far);
        if (order != 0) return order;
      }
      return 0;
    });
    return StudentAccount(
      studentId: studentId,
      name: name ?? debts.firstOrNull?.opt('studentName') ?? '',
      classId: classId ?? debts.firstOrNull?.opt('classId'),
      accountId: summary.opt('accountId'),
      available: summary.obj('available').i('amount'),
      debts: debts,
    );
  }
}

/// How a payment is shared between bills, in minor units.
///
/// `fifo` follows the server's own order. `targeted` takes what was typed.
Map<String, int> shareOut(
  StudentAccount account,
  String mode,
  int received,
  Map<String, String> typed,
  FinanceAmount money,
) {
  var funds = received + account.available;
  final shares = <String, int>{};
  for (final bill in account.debts) {
    final amount = switch (mode) {
      'fifo' => min(bill.i('remaining'), max(0, funds)),
      'targeted' => money.parse(typed[bill.id] ?? '') ?? 0,
      _ => 0,
    };
    if (amount <= 0) continue;
    shares[bill.id] = amount;
    funds -= amount;
  }
  return shares;
}

/// Instalments with what the money paid so far covers, the earliest first.
List<Json> settledInstallments(Json charge) {
  final parts = charge.list('installments')
    ..sort((a, b) {
      final order = (a.opt('dueDate') ?? '9999').compareTo(b.opt('dueDate') ?? '9999');
      return order != 0 ? order : a.id.compareTo(b.id);
    });
  var left = charge.i('allocatedAmount');
  return [
    for (final part in parts)
      () {
        final expected = part.i('expectedAmount');
        final paid = min(expected, left);
        left -= paid;
        return {
          ...part,
          'paid': paid,
          'status': paid == expected && expected > 0
              ? 'paid'
              : paid > 0
              ? 'partial'
              : 'pending',
        };
      }(),
  ];
}

/// Keep a pending collection reachable even when it settled the last bill,
/// and a pending refund reachable when it used the last of the credit.
String paymentKey(Workspace work, String student, {bool refund = false}) =>
    'pending-${jsonEncode([work.account.id, work.member.actor, work.schoolId, work.yearId, student, refund ? 'refund' : 'payment'])}';

/// Earlier versions paired a sent marker with the draft on the originating
/// bill. Look only at this student's scoped keys, including settled bills.
Json? earlierPayment(Workspace work, String student, {required bool refund}) {
  final base = 'edaya-staff-${TabDrafts.workspaceKey(work, '')}';
  final prefix = refund ? '${base}refund:$student' : '${base}payment:$student:';
  final keys = refund ? [prefix] : browser.sessionKeys().where((key) => key.startsWith(prefix));
  for (final key in keys) {
    final raw = browser.readSession(key);
    if (raw == null) continue;
    final id = (jsonDecode(raw) as Json)[PanelForm.identity];
    if (id is String && browser.readSession('edaya-staff-payment-sent-$id') != null) {
      return {'id': id, 'legacyDraft': key.substring(base.length)};
    }
  }
  return null;
}

bool hasPendingPayment(Workspace work, String student, {bool refund = false}) {
  if (tabValue(paymentKey(work, student, refund: refund)) != null) return true;
  try {
    return earlierPayment(work, student, refund: refund) != null;
  } catch (_) {
    // The editor itself refuses to send if storage cannot be checked.
    return false;
  }
}

/// Accounts that hold credit, with the student's name.
Future<List<Json>> creditAccounts(Workspace work) async {
  final accounts = <Json>[];
  while (true) {
    final part = await work.client.listEntityByPublicName('student-year-accounts', {
      ...work.financeScope,
      r'$limit': 500,
      r'$offset': accounts.length,
    });
    accounts.addAll(part);
    if (part.length < 500) break;
  }
  final credited = [
    for (final row in accounts)
      if (row.i('availableBalance') > 0 ||
          hasPendingPayment(work, row.s('studentId'), refund: true))
        row,
  ];
  if (credited.isEmpty) return const [];
  final people = <String, Json>{};
  // Names come with the payments, so a cashier without the student files can
  // still give money back.
  var offset = 0;
  while (true) {
    final page = await work.client.runQuery('get-finance-payments-page', {
      ...work.financeScope,
      'offset': offset,
      'limit': 100,
    });
    final part = page.list('rows');
    for (final row in part) {
      people[row.s('studentId')] ??= row;
    }
    offset += part.length;
    if (part.isEmpty || offset >= page.i('total')) break;
  }
  return [
    for (final row in credited)
      if (people[row['studentId']] case final person?)
        if (moneyRight(work, 'PAYMENT_REVERSE', person))
          {
            'id': row['studentId'],
            'studentId': row['studentId'],
            'studentName': person['studentName'],
            'classId': person['classId'],
            'accountId': row.id,
            'available': row.i('availableBalance'),
          },
  ]..sort((a, b) => a.s('studentName').compareTo(b.s('studentName')));
}

/// Colleagues by id. Their names are a convenience, so nothing is said when
/// this person may not read them.
Future<Map<String, String>> colleagues(Workspace work, Iterable<String?> ids) async {
  final wanted = {...ids.nonNulls};
  if (wanted.isEmpty || !work.can('STAFF_READ')) return const {};
  try {
    final found = await work.client.staffMembers.listAll({
      'id': {r'$in': wanted.toList()},
    });
    return {for (final row in found) row.id: personName(row)};
  } catch (_) {
    return const {};
  }
}

Future<Map<String, String>> classNames(Book book) async {
  try {
    return namesOf(await book.classes());
  } catch (_) {
    return const {};
  }
}
