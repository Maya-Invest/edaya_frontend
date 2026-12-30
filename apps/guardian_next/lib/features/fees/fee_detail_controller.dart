import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'models/student_charge_line.dart';

class FeeDetailController extends LevitController
    with LevitTasksMixin, WorkspaceBound {
  FeeDetailController({
    required this.feeId,
    required SchoolClientFactory schoolClient,
    required this.studentId,
    required this.academicYearId,
    required this.schoolId,
  }) : _schoolClient = schoolClient;

  final String feeId;
  final SchoolClientFactory _schoolClient;
  final String? studentId;
  final String? academicYearId;
  final String? schoolId;

  final _read = LxVar<LxStatus<StudentChargeLine>>(
    LxWaiting(),
    isSensitive: true,
  );
  late final charge = lxComputed(
    () => _read.value.lastValue,
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _read.value.failure(systemL10n().couldNotLoadFees),
    isSensitive: true,
  );

  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  Future<void> load() async {
    if (workspaceExpired) return;
    _read.value = LxWaiting.fromPrevious(_read.value);
    await runLatestOrNull('load-fee-detail', (task) async {
      try {
        final row = await _schoolClient()
            .cancelledBy(task.cancelled)
            .studentCharges
            .get(feeId);
        task.throwIfCancelled();
        if (workspaceExpired) return;
        _read.value = LxSuccess(StudentChargeLine.fromJson(row));
      } catch (error, stack) {
        task.throwIfCancelled();
        if (workspaceExpired) return;
        _read.value = LxError(error, stack);
      }
    }, metadata: personalTask);
  }

  Future<DocumentJobResult> downloadInvoice() {
    final schoolId = this.schoolId;
    final studentId = this.studentId;
    final yearId = academicYearId;
    final current = charge.value;
    if (workspaceExpired ||
        schoolId == null ||
        studentId == null ||
        yearId == null ||
        current == null) {
      return Future.value(const DocumentJobResult.missing());
    }
    return downloadReadyIssuance(
      _schoolClient(),
      sourceId: studentYearAccountSourceId(
        schoolId: schoolId,
        studentId: studentId,
        academicYearId: yearId,
        currency: current.currency,
      ),
      templateKey: 'invoice.v1',
      studentId: studentId,
      academicYearId: yearId,
    );
  }
}
