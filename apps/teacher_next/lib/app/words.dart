import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/widgets.dart';

String words(BuildContext context, String fr, String en) =>
    Localizations.localeOf(context).languageCode == 'fr' ? fr : en;

/// A mark written the way the reader writes numbers: 13,67 in French.
String markText(BuildContext context, String mark) => words(
  context,
  mark.replaceAllMapped(
    RegExp(r'(\d)\.(\d)'),
    (match) => '${match[1]},${match[2]}',
  ),
  mark,
);

/// An average with its scale, such as 13,67 / 20.
String averageText(BuildContext context, double? average, Map? grading) =>
    markText(
      context,
      formatCalculatedGrade(average, grading?.cast<String, dynamic>()),
    );
