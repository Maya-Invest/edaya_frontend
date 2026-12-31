import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// An official result as a family reads it: the value, its scale, its wording.
typedef GradeParts = ({
  String value,
  String scale,
  String? mention,

  /// Position on the scale, from 0 to 1.
  double share,
});

String gradeNumber(BuildContext context, num value, {int precision = 2}) =>
    NumberFormat.decimalPatternDigits(
      locale: context.localeTag,
      decimalDigits: value == value.roundToDouble() ? 0 : precision,
    ).format(value);

/// [row] carries `grading` or `calculation` when the server applied a scale,
/// else an average on 20 or a score on `maxScore`.
GradeParts? gradeParts(BuildContext context, Map<dynamic, dynamic> row) {
  final grading = row['grading'] ?? row['calculation'];
  final rule = grading is Map ? grading : const <dynamic, dynamic>{};
  final value = rule['reportedValue'] ?? row['average'] ?? row['score'];
  final maximum = rule['maximum'] ?? row['maxScore'] ?? 20;
  if (value is! num || maximum is! num || maximum <= 0) return null;
  final mention = rule['mention'];
  final wording = mention is Map ? mention['label'] ?? mention['code'] : null;
  return (
    value: gradeNumber(
      context,
      value,
      precision: (rule['decimalPlaces'] as num?)?.toInt() ?? 2,
    ),
    scale: '/ ${gradeNumber(context, maximum)}',
    mention: wording is String && wording.trim().isNotEmpty
        ? wording.trim()
        : null,
    share: (value / maximum).clamp(0.0, 1.0).toDouble(),
  );
}

/// The value stands out, its scale stays quiet.
class GradeText extends StatelessWidget {
  const GradeText(this.parts, {super.key, this.size = MobileText.row});

  final GradeParts parts;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = DefaultTextStyle.of(context).style.color;
    return Text.rich(
      TextSpan(
        text: parts.value,
        children: [
          TextSpan(
            text: ' ${parts.scale}',
            style: TextStyle(
              fontSize: size * .55 < 12 ? 12 : size * .55,
              fontWeight: FontWeight.w500,
              color: ink?.withValues(alpha: .7),
            ),
          ),
        ],
      ),
      style: theme.textTheme.titleLarge?.copyWith(
        fontSize: size,
        height: 1.2,
        color: ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
