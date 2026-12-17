import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';

const annualKeys = {'declaredDisciplines', 'declaredHours', 'hoursPeriod'};
const periodKeys = [
  'unspecified',
  'week',
  'month',
  'term',
  'academic_year',
  'other',
];
const weekdays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

extension TeacherLabels on StaffLabels {
  String teacherField(String key) => switch (key) {
    'firstName' => t('Prénom', 'First name'),
    'lastName' => t('Nom', 'Last name'),
    'sourceFullName' => t('Nom complet fourni', 'Original full name'),
    'identifier' => t('Matricule', 'Identifier'),
    'phone' => t('Téléphone', 'Phone'),
    'email' => t('Courriel', 'Email'),
    'assignments' => t('Affectations', 'Assignments'),
    'status' => t('Statut', 'Status'),
    'accountState' => t('Compte', 'Account'),
    'declaredDisciplines' => t('Disciplines', 'Disciplines'),
    'declaredHours' => t('Heures déclarées', 'Declared hours'),
    'hoursPeriod' => t('Périodicité', 'Hours period'),
    'assignmentSummary' => t('Détail des affectations', 'Assignment details'),
    'availabilitySummary' => t('Indisponibilités', 'Unavailability'),
    'timetable' => t('Emploi du temps', 'Timetable'),
    'availability' => t('Disponibilité', 'Availability'),
    'evaluations' => t('Évaluations', 'Assessments'),
    'family-feedback' => t('Retour des familles', 'Family feedback'),
    'documents' => 'Documents',
    'profile' => t('Profil', 'Profile'),
    'week' => t('Par semaine', 'Per week'),
    'month' => t('Par mois', 'Per month'),
    'term' => t('Par période', 'Per term'),
    'academic_year' => t('Par année scolaire', 'Per school year'),
    'other' => t('Autre', 'Other'),
    'unspecified' => t('Non précisée', 'Unspecified'),
    'monday' => t('Lundi', 'Monday'),
    'tuesday' => t('Mardi', 'Tuesday'),
    'wednesday' => t('Mercredi', 'Wednesday'),
    'thursday' => t('Jeudi', 'Thursday'),
    'friday' => t('Vendredi', 'Friday'),
    'saturday' => t('Samedi', 'Saturday'),
    'sunday' => t('Dimanche', 'Sunday'),
    _ => key,
  };

  String teacherValue(Json row, String key) {
    final text = switch (key) {
      'status' => status(lifeCycle(row)),
      'accountState' =>
        row['subjectId'] == null
            ? t('Non lié', 'Unlinked')
            : t('Lié', 'Linked'),
      'hoursPeriod' when row[key] != null =>
        row[key] == 'other'
            ? row['hoursPeriodLabel'] as String?
            : teacherField(row[key]),
      'availabilitySummary' => rows(row[key] ?? []).map(ruleSummary).join('; '),
      'assignmentSummary' => _summary(
        rows(row[key] ?? []).map(
          (r) => [
            r['kind'] == 'subject'
                ? t('Matière', 'Subject')
                : t('Principal', 'Homeroom'),
            r['className'] ?? t('Accès limité', 'Restricted'),
            r['responsibility'],
            r['status'] == 'ended'
                ? t('Terminée', 'Ended')
                : t('Active', 'Active'),
            r['startsAt']?.toString().split('T').first,
            r['endsAt']?.toString().split('T').first,
          ].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
        ),
      ),
      _ => row[key]?.toString(),
    };
    return text == null || text.isEmpty ? '—' : text;
  }

  String _summary(Iterable<String> entries) {
    final counts = <String, int>{};
    for (final entry in entries) {
      counts[entry] = (counts[entry] ?? 0) + 1;
    }
    return [
      for (final e in counts.entries)
        e.value == 1 ? e.key : '${e.key} × ${e.value}',
    ].join('; ');
  }

  String ruleSummary(Json rule) {
    String when(String key) =>
        (rule[key]?.toString() ?? '').replaceFirst('T', ' ').split('.').first;
    return [
      if (rule['recurrence'] == 'weekly') ...[
        teacherField(rule['dayOfWeek']),
        '${rule['startTime']} – ${rule['endTime']}',
        '${when('effectiveFrom').split(' ').first} – ${when('effectiveUntil').split(' ').first}',
      ] else
        '${when('startsAt')} – ${when('endsAt')}',
      if (rule['reason'] != null) rule['reason'] as String,
    ].join(' · ');
  }
}
