import 'dart:convert';

import '../../core/errors.dart';
import '../../core/json.dart';

typedef CorrectionDiff = ({String label, String before, String proposed});

/// Plain words for the parts of a correction.
class CorrectionWords {
  const CorrectionWords(this.t);
  final Translate t;

  String workflow(String? key) => switch (key) {
    'grades' => t('Marks', 'Notes'),
    'attendance' => t('Attendance', 'Présences'),
    'report_comments' => t('Report comments', 'Appréciations'),
    'logbook' => t('Logbook', 'Cahier de textes'),
    'discipline' => t('Discipline', 'Discipline'),
    _ => t('All', 'Tous'),
  };
  String state(String key) => switch (key) {
    'pending' => t('Pending', 'En attente'),
    'approved_pending_publication' => t('Awaiting publication', 'À publier'),
    'approved' => t('Approved', 'Approuvée'),
    'published' => t('Published', 'Publiée'),
    'withdrawn' => t('Withdrawn', 'Retirée'),
    'rejected' => t('Rejected', 'Refusée'),
    _ => key,
  };
  String decision(String key) => switch (key) {
    'approve' => t('Approve', 'Approuver'),
    'publish' => t('Publish', 'Publier'),
    'withdraw' => t('Withdraw', 'Retirer'),
    _ => t('Reject', 'Refuser'),
  };
  String consequence(String key, {bool short = false}) => switch (key) {
    'supersede_attendance_justification' =>
      short
          ? t('Justification affected', 'Justificatif à revoir')
          : t(
              'This replaces the justification decision. The previous decision and its evidence remain in the history.',
              'La décision de justification sera remplacée. La décision précédente et les pièces resteront dans l’historique.',
            ),
    'replace_published_report' =>
      short
          ? t('Report replacement', 'Bulletin à rééditer')
          : t(
              'The revised report keeps existing grades and rankings. Families will see it as soon as it is ready.',
              'Le bulletin révisé conservera les notes et le classement. Les familles le verront dès qu’il sera prêt.',
            ),
    'review_discipline_outcomes' =>
      short
          ? t('Check outcomes', 'Suites à vérifier')
          : t(
              'Review the updated facts. Sanctions and resolution are retained.',
              'Vérifiez les suites disciplinaires après modification des faits. Les sanctions et la résolution sont conservées.',
            ),
    _ => key,
  };
  String document(String key) => switch (key) {
    'requested' || 'rendering' => t(
      'Revised report in preparation. The previous report remains available.',
      'Nouveau bulletin en préparation. Le précédent reste disponible.',
    ),
    'ready' => t(
      'Revised report available to families.',
      'Nouveau bulletin disponible pour les familles.',
    ),
    _ => t(
      'Preparation failed. The previous report remains available.',
      'La préparation a échoué. Le bulletin précédent reste disponible.',
    ),
  };
  String history(String key) => switch (key) {
    'staff_decision' => t('Staff decision', 'Décision administrative'),
    'initial_submission' => t('Attendance submitted', 'Appel terminé'),
    'arrival' => t('Arrival recorded', 'Arrivée enregistrée'),
    'draft_saved' => t('Draft saved', 'Brouillon enregistré'),
    'submitted' => t('Submitted', 'Demande envoyée'),
    'saved' => t('Saved', 'Enregistré'),
    'validated' => t('Validated', 'Validé'),
    'correction_approved' => t('Correction approved', 'Correction approuvée'),
    'taken_over' => t('Taken over', 'Prise en charge'),
    'follow_up' => t('Follow-up added', 'Suivi ajouté'),
    'published_comment_revision' => t('Revised report', 'Bulletin révisé'),
    _ => key,
  };
  String field(String key) => switch (key) {
    'score' => t('Mark', 'Note'),
    'designation' => t('Designation', 'Mention'),
    'status' => t('Status', 'Statut'),
    'notes' => t('Comment', 'Commentaire'),
    'teacherExplanation' => t('Teacher explanation', 'Explication de l’enseignant'),
    'teacherComment' => t('Overall comment', 'Appréciation générale'),
    'title' => t('Title', 'Titre'),
    'description' => t('Facts', 'Faits'),
    'kind' => t('Type', 'Type'),
    'students' => t('Students involved', 'Élèves concernés'),
    'comment' => t('Comment', 'Appréciation'),
    'content' => t('Content', 'Contenu'),
    'objectives' => t('Objectives', 'Objectifs'),
    'homework' => t('Homework', 'Travail à faire'),
    'familySummary' => t('Family summary', 'Résumé aux familles'),
    'progress' => t('Progress', 'Progression'),
    _ => key,
  };
  String display(Object? value) => switch (value) {
    null || '' => '—',
    'present' => t('Present', 'Présent'),
    'absent' => t('Absent', 'Absent'),
    'late' => t('Late', 'En retard'),
    'scored' => t('Marked', 'Noté'),
    'exempt' => t('Exempt', 'Dispensé'),
    'met' => t('Met', 'Acquis'),
    'missed' => t('Missed', 'Non acquis'),
    'excused' => t('Excused', 'Excusé'),
    'positive' => t('Positive', 'Fait positif'),
    'minor_infraction' => t('Minor infraction', 'Infraction mineure'),
    'major_infraction' => t('Major infraction', 'Infraction majeure'),
    'emergency' => t('Emergency', 'Urgence'),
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
  final old = _progress(original?['before']), next = _progress(original?['proposal']);
  String percentage(Json? row) => row == null ? '—' : '${row['completedPercentage']}%';
  return [
    for (final key in {...old.keys, ...next.keys})
      (
        label: detail['original']?['fieldNames']?[key] as String? ?? key,
        before: percentage(old[key]),
        proposed: percentage(next[key]),
      ),
  ];
}

List<CorrectionDiff> correctionDiff(Json detail, Translate t, {Json? revision}) {
  final labels = CorrectionWords(t);
  final Json row = detail['correction'];
  final Json names = detail['original']?['fieldNames'] ?? {};
  final students = {for (final s in rows(detail['context']['students'])) s['id']: s['name']};
  String name(Object? id) => students[id] ?? t('Student', 'Élève');
  final result = <CorrectionDiff>[];
  void compare(String field, Object? before, Object? proposed, {String? label}) {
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
        for (final section in rows(before['sections'])) section['sectionId']: section['comment'],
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
      final a = _decode(before['sessionNote']), b = _decode(proposed['sessionNote']);
      for (final key in {...a.keys, ...b.keys}) {
        compare(key, a[key], b[key]);
      }
      final old = _progress(before), next = _progress(proposed);
      String? coverage(Json? item) => item == null
          ? null
          : item['completed'] == true
          ? t('Finished', 'Terminé')
          : t('Covered', 'Abordé');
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
