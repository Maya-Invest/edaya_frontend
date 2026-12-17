import '../../l10n/app_localizations.dart';

String timetableSessionKindLabel(AppLocalizations l10n, String kind) {
  return switch (kind) {
    'lesson' => l10n.timetableSessionKindLesson,
    'assessment' => l10n.timetableSessionKindAssessment,
    _ => throw ArgumentError.value(kind, 'kind'),
  };
}
