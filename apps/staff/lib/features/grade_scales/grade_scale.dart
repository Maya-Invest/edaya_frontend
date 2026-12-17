import 'dart:math' as math;

import 'package:edaya_staff/common/models/record.dart';

/// School scale scores are decimal quantities. The backend accepts 0–3
/// decimals for metadata and derives interval ends from increasing thresholds.
double? score(String value) {
  final input = value.trim().replaceAll(',', '.');
  final result = double.tryParse(input);
  return result != null && result.isFinite ? result : null;
}

String scoreText(num value) =>
    value.toString().replaceFirst(RegExp(r'\.0$'), '');

double _error(double value) =>
    4 * 2.220446049250313e-16 * math.max(1, value.abs());

bool validBounds(double minimum, double maximum, int precision) {
  if (precision < 0 || precision > 3 || minimum < 0 || maximum <= minimum) {
    return false;
  }
  final factor = math.pow(10, precision);
  return [minimum, maximum].every((bound) {
    final scaled = bound * factor;
    return scaled.isFinite &&
        (scaled - scaled.roundToDouble()).abs() <= _error(scaled);
  });
}

class GradeInterval {
  GradeInterval(Json row)
    : id = row['id'],
      letter = row['letter'],
      label = row['interpretation'] ?? '',
      minimum = (row['minScore'] as num).toDouble(),
      maximum = (row['maxScore'] as num).toDouble();
  final String? id;
  final String letter, label;
  final double minimum, maximum;
  String get title =>
      label.isEmpty || letter == label ? letter : '$letter · $label';
}

class GradeScale {
  GradeScale(Json row)
    : id = row['id'],
      schoolId = row['schoolId'],
      name = row['name'],
      shortName = row['shortName'] ?? '',
      description = row['description'] ?? '',
      minimum = (row['minScore'] as num).toDouble(),
      maximum = (row['maxScore'] as num).toDouble(),
      precision = row['decimalPlaces'] ?? 1,
      revision = row['revision'] ?? 0,
      isDefault = row['isDefault'] == true,
      continuous = row['intervalConvention'] == 'continuous',
      truncate = row['roundingMode'] == 'truncate',
      intervals = List.unmodifiable(
        rows(row['ranges']).map(GradeInterval.new),
      ) {
    if (id.isEmpty ||
        schoolId.isEmpty ||
        revision < 0 ||
        precision < 0 ||
        precision > 3 ||
        !minimum.isFinite ||
        !maximum.isFinite ||
        minimum >= maximum) {
      throw const FormatException('Invalid scale');
    }
    final seen = <String>{};
    for (final range in intervals) {
      if (range.id != null && !seen.add(range.id!) ||
          !range.minimum.isFinite ||
          !range.maximum.isFinite) {
        throw const FormatException('Invalid interval');
      }
    }
  }
  final String id, schoolId, name, shortName, description;
  final int revision, precision;
  final double minimum, maximum;
  final bool isDefault, continuous, truncate;
  final List<GradeInterval> intervals;

  /// Preserve the Svelte search terms without printing the intervals twice.
  String get searchDescription {
    if (description.isNotEmpty || intervals.any((r) => r.label.isEmpty)) {
      return description;
    }
    return intervals.reversed
        .map((r) => '${r.letter} = ${r.label}')
        .join(' · ');
  }

  bool anchored(GradeInterval? item) =>
      intervals.isEmpty || item == intervals.first;
  bool removable(GradeInterval item) =>
      continuous &&
      item.id != null &&
      intervals.contains(item) &&
      (!anchored(item) || !isDefault && intervals.length == 1);

  /// The last interval includes its maximum. Older scales keep inclusive ends.
  GradeInterval? lookup(String input) {
    final n = score(input);
    if (n == null || n < minimum || n > maximum) return null;
    final factor = math.pow(10, precision);
    final scaled = n * factor;
    final adjusted = scaled + _error(scaled);
    final value =
        (truncate ? adjusted.truncateToDouble() : adjusted.roundToDouble()) /
        factor;
    return intervals
        .where(
          (item) =>
              value >= item.minimum &&
              (value < item.maximum ||
                  value == item.maximum &&
                      (!continuous || item == intervals.last)),
        )
        .firstOrNull;
  }

  bool validInterval(GradeInterval? item, String letter, double value) {
    if (!continuous ||
        letter.trim().isEmpty ||
        !value.isFinite ||
        value < minimum ||
        value >= maximum ||
        anchored(item) && value != minimum) {
      return false;
    }
    return intervals.every(
      (other) =>
          other == item ||
          other.minimum != value && other.letter != letter.trim(),
    );
  }
}
