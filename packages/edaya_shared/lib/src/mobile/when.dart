import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../features/settings/app_date_formatting.dart';
import '../l10n/l10n_extension.dart';

/// Copy written in place, in the reader's language.
String words(BuildContext context, String fr, String en) =>
    Localizations.localeOf(context).languageCode == 'fr' ? fr : en;

/// An hour already on the school's clock, in the reader's format.
String clockText(BuildContext context, DateTime at) =>
    AppDateFormatting.clockFormat(
      context.appSettings.timeFormat.value,
      context.localeTag,
    ).format(at);

String hoursText(BuildContext context, DateTime from, DateTime to) =>
    '${clockText(context, from)} – ${clockText(context, to)}';

String _language(BuildContext context) =>
    Localizations.localeOf(context).languageCode;

/// "jeu. 12 nov."
String dayText(BuildContext context, DateTime day) =>
    DateFormat.MMMEd(_language(context)).format(day);

/// "12 novembre"
String dateText(BuildContext context, DateTime day) =>
    DateFormat.MMMMd(_language(context)).format(day);

/// Whole calendar days from [now] to [day].
int daysUntil(DateTime day, DateTime now) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// How far a day is, as people say it.
String distanceText(BuildContext context, DateTime day, DateTime now) =>
    switch (daysUntil(day, now)) {
      0 => words(context, 'aujourd’hui', 'today'),
      1 => words(context, 'demain', 'tomorrow'),
      -1 => words(context, 'hier', 'yesterday'),
      final n when n > 0 => words(context, 'dans $n jours', 'in $n days'),
      final n => words(context, 'il y a ${-n} jours', '${-n} days ago'),
    };

String toBeginningOfSentence(String text) => toBeginningOfSentenceCase(text);
