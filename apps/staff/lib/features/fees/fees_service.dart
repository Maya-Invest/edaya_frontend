import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/models/finance_amount.dart';
import 'fee.dart';

class FeesService {
  FeesService(this.work);
  final Workspace work;
  SchoolClient get client => work.client;
  bool get canRead =>
      work.yearId != null &&
      (work.can('FINANCIAL_CONFIG_READ') || work.can('PAYMENT_READ'));
  bool get canManage =>
      canRead &&
      work
          .scopes('FINANCIAL_CATALOG_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  bool get canAutomate =>
      canManage &&
      work
          .scopes('PAYMENT_RECORD')
          .any(
            (g) => switch (g) {
              SchoolGrantScope() => true,
              AllGrantScope(:final grain) => [
                GrantGrain.student,
                GrantGrain.classGroup,
                GrantGrain.gradeLevel,
              ].contains(grain),
              _ => false,
            },
          );
  late final currency = FinanceAmount(
    work.catalog['school']?['financeCurrency'] ?? '',
  );
  Json get context => {
    'schoolId': work.schoolId,
    'academicYearId': work.yearId,
  };
  void check(Json row) {
    if (row['schoolId'] != work.schoolId ||
        row['academicYearId'] != work.yearId) {
      throw const FormatException('Wrong finance context');
    }
  }

  Future<List<Fee>> list() async {
    if (!canRead) throw ApiError(403, null);
    final seen = <String>{};
    final list = <Fee>[];
    while (true) {
      final records = await client.listEntityByPublicName('catalog-services', {
        ...context,
        r'$limit': 500,
        r'$offset': list.length,
      });
      for (final row in records) {
        check(row);
        final item = Fee(row);
        if (!seen.add(item.id)) {
          throw const FormatException('Repeated catalog page');
        }
        list.add(item);
      }
      if (records.length < 500) break;
    }
    return list
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<Json> summary(String? id) async {
    if (!canRead || !work.can('PAYMENT_READ')) throw ApiError(403, null);
    final row = await client.runQuery(
      id == null ? 'get-finance-overview' : 'get-fee-finance-overview',
      {...context, 'feeId': ?id},
    );
    check(row);
    if (row['currency'] != currency.currency) {
      throw const FormatException('Wrong currency');
    }
    for (final key in [
      'netBilled',
      'applied',
      'overdue',
      'outstanding',
      'studentsAssigned',
      'overdueStudents',
    ]) {
      if (row[key] is! int) throw const FormatException('Missing total');
    }
    return row;
  }

  Future<BillingOptions> options() async {
    if (!canRead) throw ApiError(403, null);
    return BillingOptions(
      await client.runCommand('get-auto-billing-options', {}),
    );
  }

  Future<List<Json>> runs(String feeId) async {
    if (!canRead) throw ApiError(403, null);
    final response = await client.runCommand('get-fee-auto-billing', {
      'catalogServiceId': feeId,
    });
    return rows(response['runs']);
  }

  Future<void> retryBilling(String id, String request) async {
    if (!canAutomate) throw ApiError(403, null);
    final response = await client.runCommand('retry-auto-billing', {
      'runId': id,
      'requestId': request,
    });
    if (response['id'] != id) throw const FormatException('Run mismatch');
  }

  Future<Fee> save(FeeTarget target, Json payload) async {
    if (!canManage ||
        (payload.containsKey('autoBilling') ||
                (target.fee?.mode ?? 'off') != 'off') &&
            !canAutomate) {
      throw ApiError(403, null);
    }
    if (target.action == FeeAction.create) {
      if (target.fee != null ||
          payload['academicYearId'] != work.yearId ||
          payload['currency'] != currency.currency) {
        throw const FormatException('Invalid fee creation');
      }
    } else if (target.fee?.id != payload['id'] ||
        target.fee?.actions.contains(target.action) != true) {
      throw const FormatException('Invalid fee action');
    }
    final verb = target.action == FeeAction.edit ? 'update' : target.action.key;
    final row = await client.runCommand('$verb-catalog-service', payload);
    check(row);
    if (row['id'] != payload['id']) throw const FormatException('Wrong fee');
    return Fee(row);
  }
}
