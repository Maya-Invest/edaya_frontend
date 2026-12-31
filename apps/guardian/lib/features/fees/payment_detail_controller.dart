import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart'
    show GeneratedSchoolClientQueries;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/student_context_controller.dart';
import 'models/payment_record.dart';

class PaymentDetailController extends LevitController with LevitTasksMixin {
  PaymentDetailController({
    required this.paymentId,
    required SchoolClientFactory schoolClient,
    required this.students,
  }) : _schoolClient = schoolClient;

  final String paymentId;
  final SchoolClientFactory _schoolClient;
  final StudentContextController students;
  GuardianPupilSelection? _selection;
  int _generation = 0;
  @override
  Future<void> onClose() async {
    ++_generation;
    await super.onClose();
  }

  final _read = LxVar<LxStatus<PaymentRecord?>>(LxIdle(), isSensitive: true);
  late final payment = lxComputed(
    () => _read.value.valueOrNull,
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _read.value.failure(systemL10n().couldNotLoadFees),
  );

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(() => students.verifiedSelection, isSensitive: true),
      (_) => _loadSelection(),
    );
    unawaited(_loadSelection());
  }

  Future<void> _loadSelection() async {
    final selection = students.verifiedSelection;
    if (isClosed || selection == _selection) return;
    _selection = selection;
    final generation = ++_generation;
    cancelTask('_loadSelection');
    _read.value = selection == null ? LxIdle() : LxWaiting();
    if (selection == null) return;
    bool current() =>
        !isClosed &&
        generation == _generation &&
        selection == students.verifiedSelection;
    await runLatestOrNull('_loadSelection', (task) async {
      try {
        final data = await _schoolClient()
            .cancelledBy(task.cancelled)
            .getGuardianPaymentDetail({
              'studentId': selection.studentId,
              'academicYearId': selection.academicYearId,
              'paymentId': paymentId,
            });
        task.throwIfCancelled();
        if (!current()) return;
        final row = data['payment'] as Map<String, dynamic>?;
        if (row == null) {
          _read.value = const LxSuccess(null);
          return;
        }
        if (row['id'] != paymentId) {
          throw const FormatException('Unexpected payment ID');
        }
        _read.value = LxSuccess(
          PaymentRecord.fromJson(
            row,
            feeLabel: paymentDisplayLabel(
              row['kind'],
              (row['chargeLabels'] as List).cast<String>(),
            ),
          ),
        );
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (!current()) return;
        _read.value = LxError(error, stack);
      }
    }, metadata: personalTask);
  }

  Future<DocumentJobResult> downloadReceipt() {
    final current = payment.value;
    final selection = students.verifiedSelection;
    if (current == null || selection == null || selection != _selection) {
      return Future.value(const DocumentJobResult.missing());
    }
    return downloadReadyIssuance(
      _schoolClient(),
      sourceId: current.id,
      templateKey: 'receipt.v1',
      studentId: selection.studentId,
      academicYearId: selection.academicYearId,
    );
  }
}
