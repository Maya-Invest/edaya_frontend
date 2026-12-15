import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/billing/billing_service.dart';

typedef LedgerPageData = ({List<Json> rows, int total});
typedef ReversalData = ({Json payment, int available, List<Json> active});

class LedgerService {
  LedgerService(this.work);
  final Workspace work;
  late final billing = BillingService(work);
  late final fees = billing.fees;
  bool get readable => billing.readable;
  SchoolClient get client => work.client;

  void check(Json row) {
    fees.check(row);
    if (row['id'] is! String ||
        row['studentId'] is! String ||
        row['accountId'] is! String ||
        row['currency'] != fees.currency.currency ||
        row['amount'] is! int ||
        row['amount'] <= 0 ||
        !['recorded', 'reversed'].contains(row['status']) ||
        !['receipt', 'disbursement'].contains(row['kind'])) {
      throw const FormatException('Invalid receipt');
    }
  }

  Future<LedgerPageData> page(
    Json query, {
    int offset = 0,
    int limit = 50,
    Future<void>? abortTrigger,
  }) async {
    if (!readable) throw ApiError(403, null);
    final response = await client.runQueryWithAbort(
      'get-finance-payments-page',
      {...query, ...fees.context, 'offset': offset, 'limit': limit},
      abortTrigger: abortTrigger,
    );
    final list = rows(response['rows']);
    final total = response['total'] as int;
    final ids = <String>{};
    for (final row in list) {
      check(row);
      if (!ids.add(row['id']) ||
          query['paymentId'] != null && query['paymentId'] != row['id']) {
        throw const FormatException('Unexpected receipt');
      }
    }
    if (list.length > limit ||
        offset + list.length > total ||
        list.isEmpty && offset < total) {
      throw const FormatException('Invalid payment page');
    }
    return (rows: list, total: total);
  }

  Future<List<Json>> all(Json query, bool Function() active) async {
    final list = <Json>[], seen = <String>{};
    int? total;
    while (active()) {
      final next = await page(query, offset: list.length, limit: 100);
      total ??= next.total;
      if (total != next.total || next.rows.any((r) => !seen.add(r['id']))) {
        throw const FormatException('Ledger changed');
      }
      list.addAll(next.rows);
      if (list.length == total) return list;
    }
    throw StateError('Stale ledger');
  }

  bool canReverse(Json row) =>
      readable &&
      row['kind'] == 'receipt' &&
      row['status'] == 'recorded' &&
      billing.scoped('PAYMENT_REVERSE', row);
  Future<ReversalData> reversal(
    String id,
    bool Function() active, {
    Future<void>? abortTrigger,
  }) async {
    if (id.isEmpty || !work.can('PAYMENT_REVERSE')) throw ApiError(403, null);
    final payment = (await page(
      {'paymentId': id},
      limit: 1,
      abortTrigger: abortTrigger,
    )).rows.firstOrNull;
    if (payment == null) throw ApiError(404, null);
    if (!active() || !canReverse(payment)) throw ApiError(403, null);
    final summary = await client.runQueryWithAbort(
      'get-student-finance-summary',
      {'studentId': payment['studentId'], 'academicYearId': work.yearId},
      abortTrigger: abortTrigger,
    );
    for (final key in [
      'studentId',
      'academicYearId',
      'currency',
      'accountId',
    ]) {
      if (summary[key] != payment[key]) {
        throw const FormatException('Wrong account');
      }
    }
    final available = summary['available']['amount'] as int;
    final applied = <Json>[];
    if (active() && payment['hasActiveAllocations'] == true) {
      final history = await billing.history(
        payment,
        abortTrigger: abortTrigger,
      );
      applied.addAll(billing.settled(history, paymentId: id));
    }
    return (payment: payment, available: available, active: applied);
  }

  Future<void> reverse(Json payment, Json body) async {
    check(payment);
    if (!canReverse(payment) ||
        payment['id'] != body['paymentId'] ||
        body.containsKey('reverseAllocationIds') &&
            !billing.scoped('PAYMENT_ALLOCATE', payment)) {
      throw ApiError(403, null);
    }
    final response = await client.runCommand('reverse-payment', body);
    fees.check(response);
    if (response['id'] != payment['id'] ||
        response['accountId'] != payment['accountId'] ||
        response['status'] != 'reversed') {
      throw const FormatException('Reversal unconfirmed');
    }
  }

  Future<List<Json>> students(
    bool refund,
    bool Function() active, {
    Future<void>? abortTrigger,
  }) async {
    final permission = refund ? 'PAYMENT_REVERSE' : 'PAYMENT_RECORD';
    if (!readable || !work.can(permission)) throw ApiError(403, null);
    final directory = <String, Json>{};
    if (work.can('STUDENT_READ')) {
      while (active()) {
        final result = await client.getStudentDirectory({
          'sort': 'name',
          'offset': directory.length,
          'limit': 100,
        }, abortTrigger: abortTrigger);
        final part = rows(result['rows']);
        for (final row in part) {
          final id = row['id'] as String;
          if (directory.containsKey(id) ||
              row['schoolId'] != null && row['schoolId'] != work.schoolId) {
            throw const FormatException('Wrong student');
          }
          directory[id] = {
            'studentId': id,
            'studentName': name(row),
            'identifier': row['identifier'],
            'classId': row['classId'],
          };
        }
        if (directory.length >= result['total']) break;
        if (part.isEmpty) {
          throw const FormatException('Incomplete student directory');
        }
      }
    } else if (!refund) {
      throw ApiError(403, null);
    }
    if (!active()) throw StateError('Stale directory');
    if (!refund) {
      return directory.values
          .where((r) => billing.scoped(permission, r))
          .toList();
    }
    final accounts = <String, Json>{};
    while (active()) {
      final part = await client.listEntityByPublicName(
        'student-year-accounts',
        {...fees.context, r'$limit': 500, r'$offset': accounts.length},
      );
      for (final row in part) {
        fees.check(row);
        final student = row['studentId'] as String;
        if (accounts.containsKey(student) ||
            row['currency'] != fees.currency.currency ||
            row['id'] is! String ||
            row['availableBalance'] is! int) {
          throw const FormatException('Invalid account');
        }
        accounts[student] = row;
      }
      if (part.length < 500) break;
    }
    if (accounts.values.any(
      (r) =>
          r['availableBalance'] > 0 && !directory.containsKey(r['studentId']),
    )) {
      for (final payment in await all({}, active)) {
        directory.putIfAbsent(
          payment['studentId'],
          () => {
            'studentId': payment['studentId'],
            'studentName': payment['studentName'],
            'classId': payment['classId'],
          },
        );
      }
    }
    return [
      for (final student in directory.values)
        if (accounts[student['studentId']] case final account?)
          if (account['availableBalance'] > 0 &&
              billing.scoped(permission, student))
            {
              ...student,
              'accountId': account['id'],
              'availableCredit': account['availableBalance'],
            },
    ];
  }
}
