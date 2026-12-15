import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/fees/fee.dart';
import 'package:edaya_staff/features/fees/fees_service.dart';

typedef Charges = ({int total, List<Json> rows});
typedef ReminderResult = ({int issued, int denied});
const invoiceStatuses = [
  'pending',
  'partial',
  'paid',
  'overdue',
  'waived',
  'cancelled',
];
const invoiceSorts = [
  'student',
  'label',
  'net',
  'applied',
  'remaining',
  'dueDate',
  'status',
];
const dueGroups = ['outstanding', 'overdue'];

class BillingService {
  BillingService(this.work);
  final Workspace work;
  SchoolClient get client => work.client;
  late final fees = FeesService(work);
  bool get readable => work.yearId != null && work.can('PAYMENT_READ');
  bool scoped(String permission, Json charge) =>
      work.forStudent(permission, charge['studentId'], charge['classId']);
  void check(Json charge) {
    fees.check(charge);
    if (charge['currency'] != fees.currency.currency ||
        charge['id'] is! String ||
        charge['studentId'] is! String ||
        charge['remaining'] is! int ||
        charge['allocatedAmount'] is! int ||
        charge['netAmount'] is! int ||
        !invoiceStatuses.contains(charge['status'])) {
      throw const FormatException('Invalid charge');
    }
  }

  Future<List<Fee>> catalog() async {
    try {
      return await fees.list();
    } on ApiError catch (e) {
      // The catalog needs school-wide read access. A cashier may have only
      // a group of pupils, with valid access to those invoices.
      if (e.status != 403) rethrow;
      return [];
    }
  }

  Future<Charges> page(
    Json query, {
    int offset = 0,
    int limit = 50,
    Future<void>? abortTrigger,
  }) async {
    if (!readable) throw ApiError(403, null);
    final response = await client.runQueryWithAbort(
      'get-finance-billing-page',
      {...query, ...fees.context, 'offset': offset, 'limit': limit},
      abortTrigger: abortTrigger,
    );
    final list = rows(response['rows']);
    final seen = <String>{};
    for (final row in list) {
      check(row);
      if (!seen.add(row['id'])) throw const FormatException('Duplicate charge');
    }
    final total = response['total'] as int;
    if (list.length > limit ||
        offset + list.length > total ||
        list.isEmpty && offset < total) {
      throw const FormatException('Invalid charge page');
    }
    return (total: total, rows: list);
  }

  Future<List<Json>> all(
    Json query,
    bool Function() active, {
    Future<void>? abortTrigger,
  }) async {
    final list = <Json>[];
    final seen = <String>{};
    int? total;
    while (active()) {
      final next = await page(
        query,
        offset: list.length,
        limit: 100,
        abortTrigger: abortTrigger,
      );
      total ??= next.total;
      if (total != next.total || next.rows.any((row) => !seen.add(row['id']))) {
        throw const FormatException('Charge list changed');
      }
      list.addAll(next.rows);
      if (list.length == total) return list;
    }
    throw StateError('Scope changed');
  }

  Future<Json> detail(String id) async {
    if (!readable) throw ApiError(403, null);
    final row = await client.requestRoute<Json?>(
      'POST',
      '/core/queries/get-finance-billing-detail',
      body: {...fees.context, 'chargeId': id},
    );
    if (row == null) throw ApiError(404, null);
    check(row);
    if (row['id'] != id) throw const FormatException('Wrong charge');
    return row;
  }

  Future<Json> enrollment(Json charge) async {
    final id = charge['enrollmentId'] as String;
    final row = await client.getEntityByPublicName(
      'student-service-enrollments',
      id,
    );
    fees.check(row);
    if (row['id'] != id || row['studentId'] != charge['studentId']) {
      throw const FormatException('Wrong agreement');
    }
    return row;
  }

  Future<Json> history(Json charge, {Future<void>? abortTrigger}) async {
    if (!readable ||
        !scoped('PAYMENT_READ', charge) ||
        charge['accountId'] == null) {
      throw ApiError(403, null);
    }
    final reply = await client.runQueryWithAbort(
      'get-payment-settlement-history',
      {'accountId': charge['accountId']},
      abortTrigger: abortTrigger,
    );
    for (final key in [
      'accountId',
      'academicYearId',
      'studentId',
      'currency',
    ]) {
      if (reply[key] != charge[key]) {
        throw const FormatException('Wrong account history');
      }
    }
    return reply;
  }

  List<Json> settled(Json history, {String? chargeId, String? paymentId}) {
    final entries = rows(history['allocations']);
    final reversed = entries
        .map((r) => r['reversesAllocationId'])
        .whereType<String>()
        .toSet();
    return entries
        .where(
          (r) =>
              r['kind'] == 'settle' &&
              !reversed.contains(r['id']) &&
              (chargeId == null || chargeId == r['chargeId']) &&
              (paymentId == null || paymentId == r['causedByPaymentId']),
        )
        .toList();
  }

  Future<Json> allocationPreview(Json charge, Json plan) async {
    check(charge);
    if (!readable || !scoped('PAYMENT_ALLOCATE', charge)) {
      throw ApiError(403, null);
    }
    final reply = await client.runQuery('preview-account-allocation', {
      'accountId': charge['accountId'],
      'allocation': plan,
    });
    if (reply['accountId'] != charge['accountId'] ||
        reply['availableBefore'] != charge['availableCredit'] ||
        reply['availableAfter'] < 0) {
      throw const FormatException('Credit changed');
    }
    final lines = rows(reply['allocations']);
    final applied = lines.fold<int>(0, (n, r) => n + (r['amount'] as int));
    if (reply['availableBefore'] - applied != reply['availableAfter'] ||
        plan['mode'] == 'targeted' &&
            (lines.length != 1 ||
                lines.single['chargeId'] != charge['id'] ||
                lines.single['amount'] != plan['targets'][0]['amount'])) {
      throw const FormatException('Invalid allocation preview');
    }
    return reply;
  }

  Future<void> modify(String action, Json charge, Json body) async {
    check(charge);
    final applies = action == 'allocate' || action == 'unallocate';
    if (!readable ||
        !scoped(applies ? 'PAYMENT_ALLOCATE' : 'PAYMENT_RECORD', charge) ||
        action == 'cancel' && !scoped('PAYMENT_CANCEL', charge)) {
      throw ApiError(403, null);
    }
    final command = switch (action) {
      'allocate' => 'allocate-account-balance',
      'unallocate' => 'reverse-allocation',
      'adjust' || 'waive' || 'cancel' => '$action-student-charge',
      _ => throw const FormatException('Unknown charge action'),
    };
    final response = await client.runCommand(command, body);
    if (applies) {
      if (response['accountId'] != charge['accountId'] ||
          action == 'unallocate' &&
              (response['chargeId'] != charge['id'] ||
                  response['kind'] != 'reverse')) {
        throw const FormatException('Wrong credit account');
      }
    } else {
      fees.check(response);
      if (response['id'] != charge['id'] ||
          response['studentId'] != charge['studentId'] ||
          response['currency'] != charge['currency']) {
        throw const FormatException('Wrong invoice');
      }
    }
  }

  Future<void> document(
    Json record,
    String template,
    String source,
    String request,
    String language,
  ) async {
    fees.check(record);
    if (!readable || !scoped('PAYMENT_READ', record)) throw ApiError(403, null);
    final reply = await client.runCommand('request-document-issuance', {
      'requestId': request,
      'templateKey': template,
      'sourceId': source,
      'academicYearId': work.yearId,
      'studentId': record['studentId'],
      'locale': language,
    });
    if (reply['id'] is! String ||
        reply['templateKey'] != template ||
        reply['sourceId'] != source) {
      throw const FormatException('Wrong document');
    }
  }

  Future<({List<Json> charges, String? account, int available})> paymentData(
    Json student,
    bool Function() active, {
    Future<void>? abortTrigger,
  }) async {
    if (!readable || !scoped('PAYMENT_RECORD', student)) {
      throw ApiError(403, null);
    }
    final id = student['studentId'];
    final charges = await all(
      {'studentId': id, 'due': 'outstanding'},
      active,
      abortTrigger: abortTrigger,
    );
    if (!active()) throw StateError('Stale student');
    final data = await client.runQueryWithAbort('get-student-finance-summary', {
      'studentId': id,
      'academicYearId': work.yearId,
    }, abortTrigger: abortTrigger);
    if (data['studentId'] != id ||
        data['academicYearId'] != work.yearId ||
        data['currency'] != fees.currency.currency ||
        data['available']['currency'] != fees.currency.currency ||
        charges.any(
          (c) =>
              c['studentId'] != id ||
              c['accountId'] != data['accountId'] ||
              c['availableCredit'] != data['available']['amount'] ||
              c['remaining'] <= 0,
        )) {
      throw const FormatException('Inconsistent student account');
    }
    charges.sort((a, b) {
      for (final key in ['dueDate', 'createdAt', 'id']) {
        final result = (a[key] ?? '9999-12-31T23:59:59Z').compareTo(
          b[key] ?? '9999-12-31T23:59:59Z',
        );
        if (result != 0) return result;
      }
      return 0;
    });
    return (
      charges: charges,
      account: data['accountId'] as String?,
      available: data['available']['amount'] as int,
    );
  }

  Future<void> record(Json student, Json body, {bool refund = false}) async {
    if (!readable ||
        !scoped(refund ? 'PAYMENT_REVERSE' : 'PAYMENT_RECORD', student) ||
        !refund &&
            body['allocation']['mode'] != 'account_only' &&
            !scoped('PAYMENT_ALLOCATE', student)) {
      throw ApiError(403, null);
    }
    final response = await client.runCommand(
      refund ? 'refund-available-balance' : 'record-payment',
      body,
    );
    fees.check(response);
    if (response['id'] != body['id'] ||
        response['amount'] != body['amount'] ||
        response['currency'] != fees.currency.currency ||
        body['accountId'] != null &&
            response['accountId'] != body['accountId'] ||
        response['kind'] != (refund ? 'disbursement' : 'receipt')) {
      throw const FormatException('Wrong payment');
    }
  }

  String accountSource(Json charge) =>
      charge['accountId'] ??
      'sya:${work.schoolId}:${charge["studentId"]}:${work.yearId}:${charge["currency"]}';

  List<Json> reminderRequests(List<Json> items, String language) {
    final accounts = <String, Json>{};
    for (final charge in items) {
      check(charge);
      if (charge['overdue'] <= 0) continue;
      final source = accountSource(charge);
      accounts.putIfAbsent(
        source,
        () => {
          'sourceId': source,
          'studentId': charge['studentId'],
          'requestId': newUuid(),
        },
      );
    }
    return [
      for (var i = 0; i < accounts.length; i += 50)
        {
          'requestId': newUuid(),
          'templateKey': 'payment-reminder.v1',
          'academicYearId': work.yearId,
          'locale': language,
          'items': accounts.values.skip(i).take(50).toList(),
        },
    ];
  }

  Future<ReminderResult> issue(
    List<Json> batches,
    bool Function() active,
  ) async {
    int issued = 0, denied = 0;
    for (final batch in batches) {
      if (!active() || !readable || batch['academicYearId'] != work.yearId) {
        throw ApiError(403, null);
      }
      final results = await client.runCommand(
        'request-document-issuance-batch',
        batch,
      );
      final pending = {
        for (final r in rows(batch['items'])) r['requestId']: r['sourceId'],
      };
      for (final reply in rows(results['items'])) {
        if (reply['sourceId'] == null ||
            pending.remove(reply['requestId']) != reply['sourceId']) {
          throw const FormatException('Wrong document');
        }
        if (reply['status'] == 'requested') {
          issued++;
        } else {
          denied++;
        }
      }
      if (pending.isNotEmpty) throw const FormatException('Incomplete batch');
    }
    return (issued: issued, denied: denied);
  }
}
