import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/features/billing/billing_service.dart';
import 'package:edaya_staff/features/billing/charge_controller.dart'
    show InvoiceIssueState;
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../profile/student_profile_controller.dart';

typedef StudentCharge = ({String label, String status, int due});
typedef AccountMovement = ({
  String kind,
  String date,
  int signedAmount,
  int balance,
});
typedef StudentBalance = ({
  String? account,
  int available,
  int outstanding,
  int overdue,
  List<StudentCharge> charges,
  List<AccountMovement> movements,
});

class StudentFinancesController extends ReadController<StudentBalance> {
  StudentFinancesController(this.profile)
    : super(profile.session, profile.work);
  final StudentProfileController profile;
  late final _billing = BillingService(work);
  late final money = _billing.fees.currency;
  final _requests = <String, String>{};
  final _states = LxVar(<String, InvoiceIssueState>{}, isSensitive: true);
  @override
  bool get canLoad =>
      current &&
      profile.finances &&
      profile.can('PAYMENT_READ') &&
      work.yearId != null;
  Json get _scope => {
    ..._billing.fees.context,
    'studentId': profile.id,
    'classId': profile.data?['classId'],
    'currency': money.currency,
  };
  Iterable<String> get options sync* {
    final d = data;
    if (!canLoad || d == null) return;
    if (d.account != null && profile.can('FINANCIAL_REPORT_READ')) {
      yield 'account-statement.v1';
    }
    if (d.outstanding > 0) yield 'invoice.v1';
    if (d.overdue > 0) yield 'payment-reminder.v1';
  }

  InvoiceIssueState stateFor(String key) =>
      _states.value[key] ?? InvoiceIssueState.idle;
  void _set(String key, InvoiceIssueState state) =>
      _states.value = {..._states.value, key: state};
  Future<void> issue(String key, String language) async {
    if (!options.contains(key) ||
        stateFor(key) == InvoiceIssueState.requested) {
      return;
    }
    await runJoin<void>('document-$key', (task) async {
      _set(key, InvoiceIssueState.creating);
      try {
        await _billing.document(
          _scope,
          key,
          _billing.accountSource(_scope),
          _requests.putIfAbsent('$key-$language', newUuid),
          language,
        );
        if (canLoad && !task.isCancelled) {
          _set(key, InvoiceIssueState.requested);
        }
      } catch (_) {
        if (canLoad && !task.isCancelled) _set(key, InvoiceIssueState.failed);
      }
    }, metadata: privateTask);
  }

  void _check(Json data) {
    if (data['studentId'] != profile.id ||
        data['academicYearId'] != work.yearId ||
        data['currency'] != money.currency ||
        data['accountId'] != null &&
            data['accountId'] != _billing.accountSource(_scope)) {
      throw const FormatException('Wrong pupil account');
    }
  }

  @override
  Future<StudentBalance> read(LevitTaskContext task) async {
    if (!canLoad) throw ApiError(403, null);
    if (!money.supported) throw const FormatException('Missing currency');
    final query = {'studentId': profile.id, 'academicYearId': work.yearId};
    final summary = await work.client.runQueryWithAbort(
      'get-student-finance-summary',
      query,
      abortTrigger: task.cancelled,
    );
    task.throwIfCancelled();
    if (!canLoad) throw StateError('Student changed');
    _check(summary);
    int value(String key) {
      final Json amount = summary[key];
      final int result = amount['amount'];
      if (amount['currency'] != money.currency || result < 0) {
        throw const FormatException('Invalid student totals');
      }
      return result;
    }

    final available = value('available'),
        outstanding = value('outstanding'),
        overdue = value('overdue');
    final String? account = summary['accountId'];
    late final List<Json> charges;
    final moves = <AccountMovement>[];
    if (account == null) {
      // Rust creates an account on first payment, even when earlier charges exist.
      charges = await _billing.all({'studentId': profile.id}, () {
        task.throwIfCancelled();
        return canLoad;
      }, abortTrigger: task.cancelled);
      if (available != 0 ||
          charges.any(
            (c) =>
                c['studentId'] != profile.id ||
                c['accountId'] != null ||
                !_billing.scoped('PAYMENT_READ', c),
          )) {
        throw const FormatException('Wrong unpaid charge');
      }
    } else {
      final statement = await work.client.runQueryWithAbort(
        'get-student-account-statement',
        query,
        abortTrigger: task.cancelled,
      );
      _check(statement);
      if (statement['accountId'] != account ||
          statement['projectedAvailable'] != available ||
          statement['entrySum'] != available) {
        throw const FormatException('Account changed');
      }
      charges = rows(statement['charges']);
      final seen = <String>{};
      for (final entry in rows(statement['entries'])) {
        final int amount = entry['amount'];
        final String date = entry['effectiveAt'] ?? entry['recordedAt'];
        final direction = entry['direction'];
        if (amount <= 0 ||
            !seen.add(entry['id']) ||
            DateTime.tryParse(date) == null ||
            !['credit', 'debit'].contains(direction)) {
          throw const FormatException('Invalid entry');
        }
        moves.add((
          kind: entry['sourceKind'] as String,
          date: date.substring(0, 10),
          signedAmount: direction == 'credit' ? amount : -amount,
          balance: entry['resultingAvailableBalance'] as int,
        ));
      }
      if (moves.fold<int>(0, (n, row) => n + row.signedAmount) != available) {
        throw const FormatException('Incorrect balance');
      }
    }
    final seen = <String>{};
    final fees = <StudentCharge>[];
    for (final charge in charges) {
      final int due =
          charge[account == null ? 'remaining' : 'remainingObligation'];
      if (!seen.add(charge['id']) ||
          !invoiceStatuses.contains(charge['status']) ||
          due < 0) {
        throw const FormatException('Invalid fee');
      }
      fees.add((
        label: charge['label'] as String,
        status: charge['status'] as String,
        due: due,
      ));
    }
    if (outstanding != fees.fold<int>(0, (n, fee) => n + fee.due) ||
        overdue > outstanding) {
      throw const FormatException('Inconsistent outstanding amount');
    }
    return (
      account: account,
      available: available,
      outstanding: outstanding,
      overdue: overdue,
      charges: fees,
      movements: moves,
    );
  }
}
