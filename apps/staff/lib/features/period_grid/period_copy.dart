import 'package:edaya_staff/common/copy.dart';
import 'package:flutter/material.dart';

import 'period_definition.dart';

String weekday(BuildContext c, Weekday day) => switch (day) {
  Weekday.monday => c.t('Lundi', 'Monday'),
  Weekday.tuesday => c.t('Mardi', 'Tuesday'),
  Weekday.wednesday => c.t('Mercredi', 'Wednesday'),
  Weekday.thursday => c.t('Jeudi', 'Thursday'),
  Weekday.friday => c.t('Vendredi', 'Friday'),
  Weekday.saturday => c.t('Samedi', 'Saturday'),
  Weekday.sunday => c.t('Dimanche', 'Sunday'),
};

String displaySlot(BuildContext c, String value) =>
    slotName(value, english: Localizations.localeOf(c).languageCode == 'en');
String rangeLabel(BuildContext context, TimeRange time) =>
    '${weekday(context, time.day)} · ${clock(time.start)}–${clock(time.end)}';

String issueLabel(
  BuildContext c,
  PeriodIssue issue, {
  String? conflict,
  int done = 0,
}) => switch (issue) {
  PeriodIssue.invalid => c.t(
    'Choisissez au moins un jour.',
    'Choose at least one day.',
  ),
  PeriodIssue.name => c.t(
    'Indiquez un libellé pour chaque créneau.',
    'Name each slot.',
  ),
  PeriodIssue.shortName => c.t(
    'Le nom court doit comporter de 1 à 32 caractères.',
    'The short name must contain 1 to 32 characters.',
  ),
  PeriodIssue.order => c.t(
    'L’ordre doit être un entier positif.',
    'Order must be a positive whole number.',
  ),
  PeriodIssue.time => c.t(
    'Indiquez deux heures valides dans l’ordre, au format HH:mm.',
    'Enter valid times in chronological order, in HH:mm format.',
  ),
  PeriodIssue.overlap =>
    conflict == null
        ? c.t('Les créneaux se chevauchent.', 'The slots overlap.')
        : c.t('Conflit avec « $conflict ».', 'Overlaps “$conflict”.'),
  PeriodIssue.failed => c.t(
    'Échec de l’enregistrement. Vérifiez la grille avant de réessayer.',
    'Could not save. Check the grid before trying again.',
  ),
  PeriodIssue.partial => c.t(
    'Ajout interrompu après $done créneaux. Vérifiez les créneaux restants.',
    'Setup stopped after $done saved slots. Review the remaining slots.',
  ),
  PeriodIssue.forbidden => c.t('Accès refusé.', 'Access denied.'),
  PeriodIssue.stale => c.t(
    'Grille modifiée. Actualisez-la.',
    'This grid has changed. Refresh it.',
  ),
};

String presetName(BuildContext c, Preset p) => switch (p) {
  Preset.secondary => c.t('Secondaire standard', 'Standard secondary'),
  Preset.wednesday => c.t(
    'Mercredi après-midi libre',
    'Wednesday afternoon off',
  ),
  Preset.morning => c.t('Matinée seule', 'Mornings only'),
  Preset.blank => c.t('Personnalisé', 'Custom'),
};

String presetDescription(BuildContext c, Preset p) => switch (p) {
  Preset.secondary => c.t(
    '8 cours et 3 pauses de 8 h à 16 h, du lundi au vendredi.',
    '8 lessons and 3 breaks from 08:00 to 16:00, Monday to Friday.',
  ),
  Preset.wednesday => c.t(
    'Même programme, sans cours le mercredi après midi.',
    'The standard schedule with no teaching after noon on Wednesday.',
  ),
  Preset.morning => c.t(
    '5 cours et une récréation de 8 h à midi.',
    '5 lessons and a break from 08:00 to noon.',
  ),
  Preset.blank => c.t(
    'Commencez par un créneau à compléter.',
    'Start with one blank slot.',
  ),
};
