import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';

import 'dataset_catalog.dart';
import 'provision_attempt.dart';

export 'dataset_catalog.dart';
export 'provision_attempt.dart';
export 'provision_inputs.dart';

/// The Rust onboarding routes use the same authenticated transport as the
/// generated school resources. The caller selects the membership, if any.
class OnboardingService {
  const OnboardingService(this._client);
  final SchoolClient _client;

  static const _base = '/core/onboarding';

  /// Only a selected staff membership can report wizard progress. An absent
  /// status does not grant permission to create another school.
  Future<OnboardingStatus?> accountStatus() async {
    try {
      return OnboardingStatus.fromJson(
        await _client.requestRoute<Json>('GET', '$_base/account-status'),
      );
    } on ApiError catch (error) {
      if (error.status == 401 || error.status == 403) return null;
      rethrow;
    }
  }

  Future<List<DatasetChoice>> listDatasets() async {
    final result = await _client.requestRoute<Json>('GET', '$_base/datasets');
    return rows(result['datasets']).map(DatasetChoice.fromJson).toList();
  }

  Future<DatasetCatalog> getDataset(String id, String version) async {
    if (id.isEmpty ||
        id == '..' ||
        id == '.' ||
        version.isEmpty ||
        version == '..' ||
        version == '.') {
      throw const FormatException('Invalid dataset reference');
    }
    final result = await _client.requestRoute<Json>(
      'GET',
      '$_base/datasets/${Uri.encodeComponent(id)}/${Uri.encodeComponent(version)}',
    );
    if (result['id'] != id || result['version'] != version) {
      throw const FormatException('Unexpected dataset reference');
    }
    return DatasetCatalog.fromJson(result);
  }

  Future<ProvisionResult> provision(ProvisionAttempt attempt) async {
    final result = await _client.requestRoute<Json>(
      'POST',
      '$_base/provision',
      body: {
        ...attempt.payload,
        'schoolId': attempt.schoolId,
        'requestId': attempt.requestId,
      },
    );
    if (result['schoolId'] != attempt.schoolId) {
      throw const FormatException('Unexpected provisioned school');
    }
    return ProvisionResult.fromJson(result);
  }

  Future<OnboardingStatus> completeWizard() async => OnboardingStatus.fromJson(
    await _client.requestRoute<Json>(
      'POST',
      '$_base/complete-wizard',
      body: const {'maxReachedStep': 4},
    ),
  );
}

class OnboardingStatus {
  const OnboardingStatus({
    required this.wizardCompleted,
    required this.maxReachedStep,
    required this.schoolStepSubmitted,
    required this.structureStepSubmitted,
  });

  factory OnboardingStatus.fromJson(Json json) {
    final step = json['maxReachedStep'];
    if (step is! int || step < 1 || step > 4) {
      throw const FormatException('Invalid wizard step');
    }
    return OnboardingStatus(
      wizardCompleted: json['wizardCompleted'],
      maxReachedStep: step,
      schoolStepSubmitted: json['schoolStepSubmitted'],
      structureStepSubmitted: json['structureStepSubmitted'],
    );
  }

  final bool wizardCompleted, schoolStepSubmitted, structureStepSubmitted;
  final int maxReachedStep;
}

class ProvisionResult {
  ProvisionResult.fromJson(Json json)
    : schoolId = json['schoolId'],
      yearId = json['yearId'],
      periodId = json['periodId'],
      structure = json['structure'],
      staff = json['staff'],
      status = OnboardingStatus.fromJson(json['status']),
      phases = rows(json['phases']),
      replayed = json['replayed'] ?? false;

  final String schoolId, yearId, periodId;
  final Json? structure;
  final Json staff;
  final OnboardingStatus status;
  final List<Json> phases;
  final bool replayed;

  int get invitedCount => staff['invitedCount'];
}
