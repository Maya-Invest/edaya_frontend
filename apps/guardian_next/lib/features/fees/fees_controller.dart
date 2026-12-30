import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_shared/edaya_shared.dart';
import '../context/student_context_controller.dart';
import 'models/payment_record.dart';
import 'models/student_charge_line.dart';

typedef _Balance = ({
  FeesSummary summary,
  ({int expected, int paid, int overdue}) totals,
  String? accountId,
});

class FeesController extends LevitController with LevitTasksMixin {
  FeesController({
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;

  final _charges = LxVar<List<StudentChargeLine>>(const [], isSensitive: true);
  late final charges = _charges.asReadable;
  final _payments = LxVar<List<PaymentRecord>>(const [], isSensitive: true);
  late final payments = _payments.asReadable;
  final _balance = LxVar<LxStatus<_Balance>>(LxIdle(), isSensitive: true);
  late final summary = lxComputed(
    () => _balance.value.valueOrNull?.summary,
    isSensitive: true,
  );
  late final chargeTotals = lxComputed(
    () => _balance.value.valueOrNull?.totals,
    isSensitive: true,
  );
  final _history = LxVar<LxStatus<void>>(LxIdle());
  late final history = _history.asReadable;
  late final errorMessage = lxComputed(
    () => _history.value.failure(systemL10n().couldNotLoadFees),
  );
  final _nextChargeCursor = LxVar<String?>(null);
  late final nextChargeCursor = _nextChargeCursor.asReadable;
  final _nextPaymentCursor = LxVar<String?>(null);
  late final nextPaymentCursor = _nextPaymentCursor.asReadable;
  final _olderCharges = LxVar<LxStatus<void>>(LxIdle());
  late final olderCharges = _olderCharges.asReadable;
  final _olderPayments = LxVar<LxStatus<void>>(LxIdle());
  late final olderPayments = _olderPayments.asReadable;
  Completer<void>? _abort;
  GuardianPupilSelection? _selection;
  int _generation = 0;
  Future<void>? _pending;

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(() => _studentContext.verifiedSelection, isSensitive: true),
      (_) => unawaited(_select()),
    );
    unawaited(_select());
  }

  DataStatus get dataStatus {
    final selection = _studentContext.verifiedSelection;
    if (selection == null) {
      return _studentContext.isLoading.value
          ? DataStatus.loading
          : DataStatus.empty;
    }
    if (_selection != selection) return DataStatus.loading;
    return _balance.value.dataStatus((_) => false);
  }

  String get emptyMessage {
    final l10n = systemL10n();
    return _studentContext.activeStudent.value == null
        ? l10n.selectStudentToViewFees
        : l10n.noFeesOrPaymentsForYear;
  }

  Future<void> loadFeesData() => _select(refresh: true);

  Future<void> _select({bool refresh = false}) {
    if (isClosed) return Future.value();
    final selection = _studentContext.verifiedSelection;
    final changed = selection != _selection;
    final loading = _pending != null && !history.value.hasError;
    if (!changed && (!refresh || loading)) {
      return _pending ?? Future.value();
    }
    final generation = ++_generation;
    _selection = selection;
    _pending = null;
    _cancelReads();
    Levit.batch(() {
      _clear();
      if (selection == null) return;
      _balance.value = LxWaiting();
      _history.value = LxWaiting();
    });
    if (selection == null) return Future.value();
    _abort = Completer<void>();
    return _pending =
        runLatestOrNull(
          '_select',
          (task) => _read(selection, generation),
          metadata: personalTask,
        ).whenComplete(() {
          if (_generation == generation) _pending = null;
        });
  }

  void _clear() {
    _balance.value = LxIdle();
    _history.value = LxIdle();
    _charges.value = const [];
    _payments.value = const [];
    _nextChargeCursor.value = null;
    _nextPaymentCursor.value = null;
    _olderCharges.value = LxIdle();
    _olderPayments.value = LxIdle();
  }

  void _cancelReads() {
    _abort?.complete();
    _abort = null;
  }

  @override
  Future<void> onClose() async {
    _cancelReads();
    await super.onClose();
  }

  bool _current(GuardianPupilSelection selection, int generation) =>
      !isClosed &&
      generation == _generation &&
      selection == _studentContext.verifiedSelection;

  Map<String, dynamic> _scope(GuardianPupilSelection selection) => {
    'studentId': selection.studentId,
    'academicYearId': selection.academicYearId,
  };

  void _verifyScope(
    Map<String, dynamic> data,
    GuardianPupilSelection selection,
  ) {
    if (data['studentId'] != selection.studentId ||
        data['academicYearId'] != selection.academicYearId) {
      throw const FormatException('Unexpected settlement pupil or year');
    }
  }

  bool _denied(Object error) =>
      error is api.ApiError && (error.status == 401 || error.status == 403);

  /// Without a balance the page has nothing to show; without the history it
  /// still says what is left to pay.
  void _report(Object error, StackTrace stack, {bool balance = false}) =>
      Levit.batch(() {
        final denied = _denied(error);
        if (denied) {
          ++_generation;
          _pending = null;
          _cancelReads();
          _clear();
        }
        if (denied || balance) _balance.value = LxError(error, stack);
        _history.value = LxError(error, stack);
      });

  Future<void> _read(GuardianPupilSelection selection, int generation) async {
    final abort = _abort!.future;
    final query = _scope(selection);
    Future<void> readBalance() async {
      try {
        final data = await _schoolClient().getGuardianFeesSummary(
          query,
          abortTrigger: abort,
        );
        if (!_current(selection, generation)) return;
        _verifyScope(data, selection);
        final balance = FeesSummary.fromJson(data);
        _balance.value = LxSuccess((
          summary: balance,
          totals: (
            expected: data['expected'] as int,
            paid: data['paid'] as int,
            overdue: data['overdueCount'] as int,
          ),
          accountId: data['accountId'] as String?,
        ));
      } on Object catch (error, stack) {
        if (_current(selection, generation)) {
          _report(error, stack, balance: true);
        }
      }
    }

    final balance = readBalance();
    try {
      final page = await _schoolClient().getGuardianSettlements(
        query,
        abortTrigger: abort,
      );
      await balance;
      if (_current(selection, generation) && summary.value != null) {
        _applyPage(page, selection);
        _history.value = const LxSuccess(null);
      }
    } on Object catch (error, stack) {
      if (_current(selection, generation)) _report(error, stack);
    }
    await balance;
  }

  void _applyPage(
    Map<String, dynamic> page,
    GuardianPupilSelection selection, {
    bool? chargeSection,
  }) {
    _verifyScope(page, selection);
    final currency = summary.value!.currency;
    if (page['accountId'] != _balance.value.valueOrNull?.accountId ||
        page['currency'] != currency) {
      throw const FormatException('Unexpected settlement account or currency');
    }
    final lines = (page['charges'] as List).cast<Map<String, dynamic>>().map((
      row,
    ) {
      if (StudentChargeLine.currencyFromJson(row) != currency) {
        throw const FormatException('Unexpected charge currency');
      }
      return StudentChargeLine.fromJson(
        row,
        settlementCount: row['settlementCount'] as int,
      );
    }).toList();
    final records = (page['payments'] as List)
        .cast<Map<String, dynamic>>()
        .map(
          (row) => PaymentRecord.fromJson(
            row,
            feeLabel: paymentDisplayLabel(
              row['kind'],
              (row['chargeLabels'] as List).cast<String>(),
            ),
            currency: currency,
          ),
        )
        .toList();
    if (chargeSection != false) {
      final next = page['nextChargeCursor'] as String?;
      if (next != null && next == nextChargeCursor.value) {
        throw const FormatException('Charge cursor did not advance');
      }
      _charges.value = {
        for (final line in [...charges.value, ...lines]) line.id: line,
      }.values.toList();
      _nextChargeCursor.value = next;
    }
    if (chargeSection != true) {
      final next = page['nextPaymentCursor'] as String?;
      if (next != null && next == nextPaymentCursor.value) {
        throw const FormatException('Payment cursor did not advance');
      }
      _payments.value = {
        for (final record in [...payments.value, ...records]) record.id: record,
      }.values.toList();
      _nextPaymentCursor.value = next;
    }
  }

  Future<void> loadMoreCharges() => _loadMore(true);
  Future<void> loadMorePayments() => _loadMore(false);

  Future<void> _loadMore(bool chargeSection) async {
    final selection = _selection;
    final generation = _generation;
    final older = chargeSection ? _olderCharges : _olderPayments;
    final cursor = (chargeSection ? nextChargeCursor : nextPaymentCursor).value;
    if (selection == null ||
        !_current(selection, generation) ||
        cursor == null ||
        older.value.isWaiting) {
      return;
    }
    older.value = LxWaiting();
    try {
      final page = await _schoolClient().getGuardianSettlements({
        ..._scope(selection),
        'cursor': cursor,
      }, abortTrigger: _abort!.future);
      if (_current(selection, generation)) {
        _applyPage(page, selection, chargeSection: chargeSection);
        older.value = const LxSuccess(null);
      }
    } on Object catch (error, stack) {
      if (!_current(selection, generation)) return;
      if (_denied(error)) {
        _report(error, stack);
      } else {
        older.value = LxError(error, stack);
      }
    }
  }

  int get overdueCount => chargeTotals.value?.overdue ?? 0;
  int get totalExpected => chargeTotals.value?.expected ?? 0;
  int get totalPaid => chargeTotals.value?.paid ?? 0;
  int get totalBalance => summary.value?.outstanding ?? 0;

  Future<DocumentJobResult> downloadStatement({required String? schoolId}) {
    final selection = _studentContext.verifiedSelection;
    final studentId = selection?.studentId;
    final yearId = selection?.academicYearId;
    final currency = summary.value?.currency;
    if (selection != _selection ||
        schoolId != selection?.schoolId ||
        schoolId == null ||
        studentId == null ||
        yearId == null ||
        currency == null) {
      return Future.value(const DocumentJobResult.missing());
    }
    return downloadReadyIssuance(
      _schoolClient(),
      sourceId: studentYearAccountSourceId(
        schoolId: schoolId,
        studentId: studentId,
        academicYearId: yearId,
        currency: currency,
      ),
      templateKey: 'account-statement.v1',
      studentId: studentId,
      academicYearId: yearId,
    );
  }
}

class PaymentDetailsController extends LevitController {
  PaymentDetailsController({
    required this.payment,
    required SchoolClientFactory schoolClient,
    required this.studentId,
    required this.academicYearId,
  }) : _schoolClient = schoolClient;

  final PaymentRecord payment;
  final SchoolClientFactory _schoolClient;
  final String? studentId;
  final String? academicYearId;

  Future<DocumentJobResult> downloadReceipt() {
    return downloadReadyIssuance(
      _schoolClient(),
      sourceId: payment.id,
      templateKey: 'receipt.v1',
      studentId: studentId,
      academicYearId: academicYearId,
    );
  }
}

class ChargeDetailsController extends LevitController {
  ChargeDetailsController({
    required this.charge,
    required SchoolClientFactory schoolClient,
    required this.studentId,
    required this.academicYearId,
    required this.schoolId,
  }) : _schoolClient = schoolClient;

  final StudentChargeLine charge;
  final SchoolClientFactory _schoolClient;
  final String? studentId;
  final String? academicYearId;
  final String? schoolId;

  Future<DocumentJobResult> downloadInvoice() {
    final schoolId = this.schoolId;
    final studentId = this.studentId;
    final yearId = academicYearId;
    if (schoolId == null || studentId == null || yearId == null) {
      return Future.value(const DocumentJobResult.missing());
    }
    return downloadReadyIssuance(
      _schoolClient(),
      sourceId: studentYearAccountSourceId(
        schoolId: schoolId,
        studentId: studentId,
        academicYearId: yearId,
        currency: charge.currency,
      ),
      templateKey: 'invoice.v1',
      studentId: studentId,
      academicYearId: yearId,
    );
  }
}
