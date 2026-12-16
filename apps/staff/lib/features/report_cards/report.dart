import 'package:edaya_staff/common/models/record.dart';

String reportedGrade(Json row) {
  final grading = row['grading'];
  final value = grading?['reportedValue'] ?? grading?['value'];
  if (value is num && grading['maximum'] != null) {
    return "${value.toStringAsFixed(grading['decimalPlaces'] ?? 2)} / ${grading['maximum']}";
  }
  final raw = row['overallAverage'] ?? row['average'];
  return raw is num ? raw.toStringAsFixed(2) : '—';
}

String rank(Json row) {
  final position = row['rank'],
      size = row['classSize'] ?? row['participantCount'];
  if (position is! int || position <= 0 || size is! int || size < position) {
    return '—';
  }
  return '$position/$size';
}

bool annualResult(Json row) => row['aggregation']?['source'] == 'report_cards';
bool publishable(Json row) =>
    row['status'] == 'draft' &&
    row['revisedDraft'] == null &&
    row['calculationStale'] != true &&
    (row['pendingAssessmentIds'] as List? ?? []).isEmpty &&
    (row['pendingCorrectionIds'] as List? ?? []).isEmpty &&
    row['version'] is int &&
    row['gradingPolicyRevision'] is int &&
    row['reportConfigurationRevision'] is int;
Json publishReview(Json row) => {
  'id': row['id'],
  'studentId': row['studentId'],
  'periodId': row['periodId'],
  'publishedAt': DateTime.now().toUtc().toIso8601String(),
  'reviewedDraftVersion': row['version'],
  'reviewedGradingRevision': row['gradingPolicyRevision'],
  'reviewedReportConfigurationRevision': row['reportConfigurationRevision'],
};
bool sameReport(Json stored, Json draft) => [
  'id',
  'classGroupId',
  'studentId',
  'academicYearId',
  'periodId',
].every((k) => draft[k] == stored[k]);
List<Json> sections(Json result) {
  final list = <Json>[];
  void visit(Json node) {
    list.add(node);
    for (final item in rows(node['subResults'] ?? [])) {
      visit(item);
    }
  }

  for (final section in rows(result['sectionResults'] ?? [])) {
    visit(section);
  }
  return list;
}

class ReportSelection {
  ReportSelection(
    this.results,
    this.periods,
    this.params,
    String? fallback, {
    this.detail = false,
  }) {
    final requested = params['reportPeriod'] ?? fallback;
    final ids = periods.map((v) => v['id']).toSet();
    annual = detail
        ? results.isNotEmpty && annualResult(results.first)
        : requested == 'annual' || annualTargets.contains(requested);
    final target = params['annualTarget'] ?? requested;
    period = detail
        ? results.single['periodId']
        : annual
        ? (annualTargets.contains(target)
              ? target
              : annualTargets.length == 1
              ? annualTargets.first
              : null)
        : ids.contains(requested)
        ? requested
        : fallback;
    final candidates = results.where(
      (v) => v['periodId'] == period && annualResult(v) == annual,
    );
    ambiguous = candidates.length > 1;
    stored = ambiguous ? null : candidates.firstOrNull;
    final Json? draft = stored?['revisedDraft'];
    if (draft != null && !sameReport(stored!, draft)) {
      throw const FormatException('Invalid revision');
    }
    reviewing =
        draft != null &&
        (params['reportVersion'] == 'draft' ||
            detail && params['reportVersion'] != 'published');
    visible = reviewing ? draft : stored;
  }
  final List<Json> results, periods;
  final Map<String, String> params;
  final bool detail;
  late final String? period;
  late final bool annual, ambiguous, reviewing;
  late final Json? visible, stored;
  Set<String> get annualTargets =>
      results.where(annualResult).map((r) => r['periodId'] as String).toSet();
  String? label(String? id) =>
      periods.where((v) => v['id'] == id).firstOrNull?['name'];
}
