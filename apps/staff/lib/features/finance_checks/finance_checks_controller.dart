import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/finance_amount.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

class FinanceCheck {
  FinanceCheck(Json row, this.account)
    : id = row[account ? 'accountId' : 'chargeId'],
      student = row['studentId'],
      projected = row[account ? 'projectedAvailable' : 'projectedAllocated'],
      actual = row[account ? 'entrySum' : 'settlement'],
      difference = row['difference'] {
    if (id.isEmpty || student.isEmpty || difference != projected - actual) {
      throw const FormatException('Invalid reconciliation');
    }
  }
  final bool account;
  final String id, student;
  final int projected, actual, difference;
  bool get differs => difference != 0;
}

typedef Checks = ({
  List<FinanceCheck> items,
  int accounts,
  int charges,
  int differences,
});

class FinanceChecksController extends ReadController<Checks> {
  FinanceChecksController(super.session, super.work);
  late final money = FinanceAmount(
    work.catalog['school']?['financeCurrency'] ?? '',
  );
  static bool allowed(Workspace work) => work
      .scopes('FINANCIAL_REPORT_READ')
      .whereType<SchoolGrantScope>()
      .isNotEmpty;
  @override
  bool get canLoad => allowed(work);
  late final search = own(TextEditingController());
  final _query = LxVar('', isSensitive: true);
  final _kind = LxVar('all');
  final _limit = LxVar(30);
  final _failed = LxVar(false);
  final _showAll = LxVar(false);
  String get kind => _kind.value;
  bool get failed => _failed.value;
  int get limit => _limit.value;
  bool get showAll => _showAll.value;
  bool get differencesOnly => !showAll && data?.differences != 0;
  int get filters =>
      (kind == 'all' ? 0 : 1) + (showAll && data?.differences != 0 ? 1 : 0);
  void resetFilters() {
    _showAll.value = false;
    filter('all');
  }

  void toggle() {
    _showAll.value = !showAll;
    _limit.value = 30;
  }

  void type(String value) {
    _query.value = value.trim().toLowerCase();
    _limit.value = 30;
  }

  void filter(String value) {
    _kind.value = value;
    _limit.value = 30;
  }

  void more() => _limit.value += 30;
  List<FinanceCheck> get matched {
    final needle = _query.value;
    return (data?.items ?? <FinanceCheck>[])
        .where(
          (r) =>
              (!differencesOnly || r.differs) &&
              (kind == 'all' || (kind == 'accounts') == r.account) &&
              (r.student.toLowerCase().contains(needle) ||
                  r.id.toLowerCase().contains(needle)),
        )
        .toList();
  }

  @override
  Future<Checks> read(LevitTaskContext task) async {
    if (!canLoad) throw ApiError(403, null);
    if (!money.supported) throw const FormatException('Missing currency');
    final response = await work.client.runQueryWithAbort(
      'get-finance-reconciliation',
      {'schoolId': work.schoolId, 'academicYearId': ?work.yearId},
      abortTrigger: task.cancelled,
    );
    if (response['schoolId'] != work.schoolId ||
        response['academicYearId'] != work.yearId) {
      throw const FormatException('Wrong scope');
    }
    final accounts = rows(response['accounts']);
    final charges = rows(response['charges']);
    final items = [
      for (final row in accounts) FinanceCheck(row, true),
      for (final row in charges) FinanceCheck(row, false),
    ];
    final differences = items.where((row) => row.differs).length;
    if (response['balanced'] != (differences == 0) ||
        items.map((row) => (row.account, row.id)).toSet().length !=
            items.length) {
      throw const FormatException('Inconsistent totals');
    }
    return (
      items: items,
      accounts: accounts.length,
      charges: charges.length,
      differences: differences,
    );
  }

  List<List<Object?>> get csv => [
    ['kind', 'id', 'studentId', 'projected', 'actual', 'difference'],
    for (final r in data!.items)
      [
        r.account ? 'account' : 'charge',
        r.id,
        r.student,
        r.projected,
        r.actual,
        r.difference,
      ],
  ];
  void export() {
    if (!current || !canLoad || data == null) return;
    try {
      _failed.value = false;
      downloadCsv('reconciliation.csv', csv);
    } catch (_) {
      _failed.value = true;
    }
  }
}
