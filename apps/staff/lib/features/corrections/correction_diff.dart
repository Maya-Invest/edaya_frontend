import 'dart:convert';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:intl/intl.dart';

typedef CorrectionDiff = ({String label, String before, String proposed});

extension CorrectionCopy on StaffLabels {
  String timestamp(String? raw) {
    final stamp = DateTime.tryParse(raw ?? '')?.toLocal();
    if (stamp == null) return '—';
    final offset = stamp.timeZoneOffset;
    final minutes = offset.inMinutes.abs();
    final hours = (minutes ~/ 60).toString().padLeft(2, '0');
    final rest = (minutes % 60).toString().padLeft(2, '0');
    final zone = minutes == 0
        ? 'UTC'
        : 'UTC${offset.isNegative ? '−' : '+'}$hours:$rest';
    return '${DateFormat.yMMMd(language).add_Hm().format(stamp)} $zone';
  }

  String workflow(String? key) => switch (key) {
    'grades' => t('Notes', 'Grades'),
    'attendance' => t('Présences', 'Attendance'),
    'report_comments' => t('Appréciations', 'Report comments'),
    'logbook' => t('Cahier de textes', 'Logbook'),
    'discipline' => t('Discipline', 'Discipline'),
    _ => t('Tous', 'All'),
  };
  String state(String key) => switch (key) {
    'pending' => t('En attente', 'Pending'),
    'approved_pending_publication' => t('À publier', 'Awaiting publication'),
    'approved' => t('Approuvée', 'Approved'),
    'published' => t('Publiée', 'Published'),
    'withdrawn' => t('Retirée', 'Withdrawn'),
    'rejected' => t('Refusée', 'Rejected'),
    _ => status(key),
  };
  String decision(String key) => switch (key) {
    'approve' => t('Approuver', 'Approve'),
    'publish' => t('Publier', 'Publish'),
    'withdraw' => t('Retirer', 'Withdraw'),
    _ => t('Refuser', 'Reject'),
  };
  String consequence(String key, {bool short = false}) => switch (key) {
    'supersede_attendance_justification' =>
      short
          ? t('Justificatif à revoir', 'Justification affected')
          : t(
              'La décision de justification sera remplacée. La décision précédente et les pièces resteront dans l’historique.',
              'This replaces the justification decision. The previous decision and its evidence remain in the history.',
            ),
    'replace_published_report' =>
      short
          ? t('Bulletin à rééditer', 'Report replacement')
          : t(
              'Le bulletin révisé conservera les notes et le classement. Les familles le verront dès qu’il sera prêt.',
              'The revised report keeps existing grades and rankings. Families will see it as soon as it is ready.',
            ),
    'review_discipline_outcomes' =>
      short
          ? t('Suites à vérifier', 'Check outcomes')
          : t(
              'Vérifiez les suites disciplinaires après modification des faits. Les sanctions et la résolution sont conservées.',
              'Review the updated facts. Sanctions and resolution are retained.',
            ),
    _ => key,
  };
  String document(String key) => switch (key) {
    'requested' || 'rendering' => t(
      'Nouveau bulletin en préparation. Le précédent reste disponible.',
      'Revised report in preparation. The previous report remains available.',
    ),
    'ready' => t(
      'Nouveau bulletin disponible pour les familles.',
      'Revised report available to families.',
    ),
    _ => t(
      'La préparation a échoué. Le bulletin précédent reste disponible.',
      'Preparation failed. The previous report remains available.',
    ),
  };
  String history(String key) => switch (key) {
    'staff_decision' => t('Décision administrative', 'Staff decision'),
    'initial_submission' => t('Appel terminé', 'Attendance submitted'),
    'arrival' => t('Arrivée enregistrée', 'Arrival recorded'),
    'draft_saved' => t('Brouillon enregistré', 'Draft saved'),
    'submitted' => t('Demande envoyée', 'Submitted'),
    'saved' => t('Enregistré', 'Saved'),
    'validated' => t('Validé', 'Validated'),
    'correction_approved' => t('Correction approuvée', 'Correction approved'),
    'taken_over' => t('Prise en charge', 'Taken over'),
    'follow_up' => t('Suivi ajouté', 'Follow-up added'),
    'published_comment_revision' => t('Bulletin révisé', 'Revised report'),
    _ => key,
  };
  String field(String key) => switch (key) {
    'score' => t('Note', 'Score'),
    'designation' => t('Mention', 'Designation'),
    'status' => t('Statut', 'Status'),
    'notes' => t('Commentaire', 'Comment'),
    'teacherExplanation' => t(
      'Explication de l’enseignant',
      'Teacher explanation',
    ),
    'teacherComment' => t('Appréciation générale', 'Overall comment'),
    'title' => t('Titre', 'Title'),
    'description' => t('Faits', 'Facts'),
    'kind' => t('Type', 'Type'),
    'students' => t('Élèves concernés', 'Students involved'),
    'comment' => t('Appréciation', 'Comment'),
    'content' => t('Contenu', 'Content'),
    'objectives' => t('Objectifs', 'Objectives'),
    'homework' => t('Travail à faire', 'Homework'),
    'familySummary' => t('Résumé aux familles', 'Family summary'),
    'progress' => t('Progression', 'Progress'),
    _ => key,
  };
  String display(Object? value) => switch (value) {
    null || '' => '—',
    'present' => t('Présent', 'Present'),
    'absent' => t('Absent', 'Absent'),
    'late' => t('En retard', 'Late'),
    'scored' => t('Noté', 'Scored'),
    'exempt' => t('Dispensé', 'Exempt'),
    'met' => t('Acquis', 'Met'),
    'missed' => t('Non acquis', 'Missed'),
    'excused' => t('Excusé', 'Excused'),
    'positive' => t('Fait positif', 'Positive'),
    'minor_infraction' => t('Infraction mineure', 'Minor infraction'),
    'major_infraction' => t('Infraction majeure', 'Major infraction'),
    'emergency' => t('Urgence', 'Emergency'),
    List values => values.join('\n'),
    _ => value.toString(),
  };
}

Json _decode(String? raw) {
  try {
    final value = jsonDecode(raw ?? '');
    if (value is Json) {
      return value['edayaLogbook'] is Json ? value['edayaLogbook'] : value;
    }
  } on FormatException {
    // Older session notes contain plain text.
  }
  return {'content': raw};
}

Map<String, Json> _progress(Json? value) => {
  for (final i in rows(value?['progress'] ?? [])) i['matterId']: i,
};
List<CorrectionDiff> legacyDiff(Json detail) {
  final Json? original = detail['original']?['legacyOriginal'];
  final old = _progress(original?['before']),
      next = _progress(original?['proposal']);
  String percentage(Json? row) =>
      row == null ? '—' : '${row['completedPercentage']}%';
  return [
    for (final key in {...old.keys, ...next.keys})
      (
        label: detail['original']?['fieldNames']?[key] as String? ?? key,
        before: percentage(old[key]),
        proposed: percentage(next[key]),
      ),
  ];
}

List<CorrectionDiff> correctionDiff(
  Json detail,
  StaffLabels labels, {
  Json? revision,
}) {
  final Json row = detail['correction'];
  final Json names = detail['original']?['fieldNames'] ?? {};
  final students = {
    for (final s in rows(detail['context']['students'])) s['id']: s['name'],
  };
  String name(Object? id) => students[id] ?? labels.t('Élève', 'Student');
  final result = <CorrectionDiff>[];
  void compare(
    String field,
    Object? before,
    Object? proposed, {
    String? label,
  }) {
    if (before == proposed || jsonEncode(before) == jsonEncode(proposed)) {
      return;
    }
    result.add((
      label: label ?? labels.field(field),
      before: labels.display(before),
      proposed: labels.display(proposed),
    ));
  }

  if (row['workflow'] == 'grades') {
    for (final change in rows((revision ?? row)['changes'])) {
      for (final k in ['score', 'designation', 'status', 'notes']) {
        compare(
          k,
          change['before'][k],
          change['proposed'][k],
          label: '${name(change['studentId'])} · ${labels.field(k)}',
        );
      }
    }
    return result;
  }
  final Json before = row['before'], proposed = (revision ?? row)['proposal'];
  for (final key in [
    'status',
    'notes',
    'teacherExplanation',
    'teacherComment',
    'title',
    'description',
    'kind',
  ]) {
    compare(key, before[key], proposed[key]);
  }
  switch (row['workflow']) {
    case 'discipline':
      String people(Json r) => (r['studentIds'] as List).map(name).join(', ');
      compare('students', people(before), people(proposed));
    case 'report_comments':
      final sections = {
        for (final section in rows(before['sections']))
          section['sectionId']: section['comment'],
      };
      for (final (index, section) in rows(proposed['sections']).indexed) {
        final key = section['sectionId'];
        compare(
          'comment',
          sections[key],
          section['comment'],
          label: names[key] ?? '${labels.field('comment')} ${index + 1}',
        );
      }
    case 'logbook':
      final a = _decode(before['sessionNote']),
          b = _decode(proposed['sessionNote']);
      for (final key in {...a.keys, ...b.keys}) {
        compare(key, a[key], b[key]);
      }
      final old = _progress(before), next = _progress(proposed);
      String? coverage(Json? item) => item == null
          ? null
          : item['completed'] == true
          ? labels.t('Terminé', 'Finished')
          : labels.t('Abordé', 'Covered');
      for (final (index, key) in {...old.keys, ...next.keys}.indexed) {
        final label = names[key] ?? '${labels.field('progress')} ${index + 1}';
        compare(key, coverage(old[key]), coverage(next[key]), label: label);
        compare(
          key,
          old[key]?['notes'] ?? '',
          next[key]?['notes'] ?? '',
          label: '$label · ${labels.field('notes')}',
        );
      }
  }
  return result;
}
