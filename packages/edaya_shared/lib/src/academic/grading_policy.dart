import 'package:intl/intl.dart';

import '../l10n/l10n_lookup.dart';

String formatGradeNumber(num? value, {int? precision, String? locale}) {
  if (value == null) return '—';
  final format = NumberFormat.decimalPattern(locale ?? systemL10n().localeName);
  format.turnOffGrouping();
  format.maximumFractionDigits = precision ?? 12;
  format.minimumFractionDigits = precision ?? 0;
  return format.format(value);
}

/// A read-only level/year policy. Original entries are never rewritten here.
class GradingPolicyView {
  GradingPolicyView(this.data);
  final Map<String, dynamic> data;
  int get revision => (data['revision'] as num).toInt();
}

/// Formats immutable report or assessment calculation metadata.
String formatCalculatedGrade(double? value, Map<String, dynamic>? calculation) {
  if (value == null) return '—';
  final precision = (calculation?['decimalPlaces'] as num?)?.toInt() ?? 2;
  final maximum = calculation?['maximum'] ?? 20;
  final code = (calculation?['mention'] as Map?)?['code'];
  final reported = calculation?['reportedValue'] as num? ?? value;
  return '${formatGradeNumber(reported, precision: precision)} / ${formatGradeNumber(maximum as num)}${code == null ? '' : ' · $code'}';
}

/// Fill missing backend positions only for a verified complete teacher roster.
/// Inputs are the unfiltered official result rows, before outbox edits.
List<Map<String, dynamic>> withOfficialRanks(
  List<Map<String, dynamic>> rows, {
  required bool complete,
  bool averages = false,
}) {
  if (!complete) return rows;
  final groups = <Object, List<({int index, double value})>>{};
  for (var index = 0; index < rows.length; index++) {
    final row = rows[index], grade = row['grading'] ?? row['calculation'];
    if (row['designation'] == 'absent' || row['designation'] == 'exempt')
      continue;
    final value = grade is Map
        ? grade['reportedValue']
        : row[averages ? 'average' : 'score'];
    if (value is! num || !value.isFinite) continue;
    final group = grade is Map
        ? (
            grade['scaleId'],
            grade['scaleRevision'],
            grade['policyRevision'],
            grade['units'],
          )
        : 'legacy';
    (groups[group] ??= []).add((
      index: index,
      value: grade is Map ? value.toDouble() : (value * 100).round() / 100,
    ));
  }
  final ranked = [...rows];
  for (final entries in groups.values) {
    entries.sort((a, b) => b.value.compareTo(a.value));
    var rank = 0;
    for (var i = 0; i < entries.length; i++) {
      final item = entries[i];
      if (i == 0 || entries[i - 1].value != item.value) rank = i + 1;
      final row = rows[item.index];
      if (row['rank'] == null && row['participantCount'] == null)
        ranked[item.index] = {
          ...row,
          'rank': rank,
          'participantCount': entries.length,
        };
    }
  }
  return ranked;
}
