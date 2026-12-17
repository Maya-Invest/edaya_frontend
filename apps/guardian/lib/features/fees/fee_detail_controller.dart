import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'models/student_charge_line.dart';

class FeeDetailController extends LevitController
    with LevitReactiveTasksMixin, WorkspaceBound {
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

  final _charge = LxVar<StudentChargeLine?>(null, isSensitive: true);
  late final charge = _charge.asReadable;
  final _errorMessage = LxVar('', isSensitive: true);
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  Future<void> load() async {
    if (workspaceExpired) return;
    await runLatestOrNull('load-fee-detail', (task) async {
      try {
        final row = await _schoolClient().studentCharges.get(feeId);
        task.throwIfCancelled();
        if (workspaceExpired) return;
        final charge = StudentChargeLine.fromJson(row);
        Levit.batch(() {
          _errorMessage.value = '';
          _charge.value = charge;
        });
      } catch (error) {
        task.throwIfCancelled();
        if (workspaceExpired) return;
        Levit.batch(() {
          _errorMessage.value = systemL10n().couldNotLoadFees(error.toString());
          _charge.value = null;
        });
      }
    });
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
