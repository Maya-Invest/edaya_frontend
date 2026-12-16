import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'assessment.dart';
import 'assessment_editor_controller.dart';
import 'assessment_detail_controller.dart';
import 'assessments_controller.dart';
import 'grading_controller.dart';
import 'marks_review.dart';
import '../teachers/teacher_profile_controller.dart';
import 'teacher_assessments_controller.dart';
part 'teacher_assessments.dart';
part 'assessment_editor.dart';
part 'assessment_detail.dart';
part 'grading_page.dart';

extension _Labels on StaffLabels {
  String assessment(String key) => switch (key) {
    'all' => t('Tous les types', 'All types'),
    'quiz' => t('Interrogation', 'Quiz'),
    'homework' => t('Devoir', 'Homework'),
    'project' => t('Projet', 'Project'),
    'other' => t('Autre', 'Other'),
    'create' => t('Créer une évaluation', 'Create assessment'),
    'edit' => t('Modifier', 'Edit'),
    'delete' => t('Supprimer', 'Delete'),
    'complete' => t('Terminer', 'Complete'),
    'attachments' => t('Pièces jointes', 'Attachments'),
    'attach' => t('Gérer les pièces jointes', 'Manage attachments'),
    'details' => t('Détails', 'Details'),
    'grading' => t('Notation', 'Grading'),
    'grade-entry' => t('Saisir les notes', 'Enter grades'),
    'denied' => t('Accès refusé', 'Access denied'),
    'unavailable' => t(
      'Évaluation indisponible pour cette période.',
      'Assessment unavailable for this period.',
    ),
    'locked' => t('Période verrouillée', 'Locked period'),
    'save' => t(
      'Échec de l’enregistrement. Vérifiez la saisie et réessayez.',
      'Could not save. Check your changes and try again.',
    ),
    'load' => t(
      'Impossible de charger les matières.',
      'Could not load subjects.',
    ),
    'stale' => t(
      'La fiche a changé. Actualisez avant de continuer.',
      'This record changed. Refresh before continuing.',
    ),
    'title' => t('Le titre est obligatoire.', 'A title is required.'),
    'date' => t('Date invalide.', 'Invalid date.'),
    'numeric' => t(
      'Le maximum et le coefficient doivent être positifs.',
      'Enter a positive maximum and weight.',
    ),
    'time' => t(
      'Vérifiez les heures. La fin doit suivre le début.',
      'Check the times. End must follow start.',
    ),
    'file' => t(
      'Chaque fichier doit avoir un nom et une taille.',
      'Each file needs a name and size.',
    ),
    'due' => t('Échéance', 'Due'),
    'assigned' => t('Attribué le', 'Assigned'),
    'total' => t('Notes saisies', 'Graded'),
    'submissions' => t('Rendus', 'Submissions'),
    'weight' => t('Coefficient', 'Weight'),
    'maximum' => t('Note maximale', 'Maximum score'),
    'updating' => t('Recalcul en cours', 'Recalculating'),
    'average' => t('Moyenne', 'Average'),
    'submit-marks' => t('Soumettre les notes', 'Submit marks'),
    'correct-mark' ||
    'request-correction' => t('Demander une correction', 'Request correction'),
    'approve-correction' => t('Approuver', 'Approve'),
    'reject-correction' => t('Refuser', 'Reject'),
    'withdraw-correction' => t('Retirer la demande', 'Withdraw request'),
    'pending' => t('En attente', 'Pending'),
    'approved' => t('Approuvée', 'Approved'),
    'rejected' => t('Refusée', 'Rejected'),
    'withdrawn' => t('Retirée', 'Withdrawn'),
    'draft' => t('Brouillon', 'Draft'),
    'submitted' => t('Soumis', 'Submitted'),
    'late' => t('En retard', 'Late'),
    'missing' => t('Non rendu', 'Missing'),
    'absent' => 'Absent',
    'exempt' => t('Dispensé', 'Exempt'),
    'scored' => t('Noté', 'Scored'),
    'invalid' => t(
      'Vérifiez les notes et le motif.',
      'Check the grades and reason.',
    ),
    'verify' => t(
      'Note enregistrée. Actualisez pour vérifier la version avant de poursuivre.',
      'Saved. Verify the revision before continuing.',
    ),
    'lockedGrade' => t(
      'Saisie verrouillée pour cette évaluation.',
      'Grade entry is locked for this assessment.',
    ),
    'reason' => t('Motif obligatoire', 'Reason required'),
    _ => key,
  };
  String formatDay(String value) =>
      SchoolDates.displayDate(civilDay(value), language);
  String date(Assessment row) => [
    if (row.homework) assessment('due'),
    if (row.date.isNotEmpty) formatDay(row.date),
  ].join(' · ');
  String average(Assessment item) => item.stats.updating
      ? assessment('updating')
      : item.stats.average == null
      ? '—'
      : '${item.stats.average} / ${item.stats.maximum}';
}

class AssessmentsPage extends LScopedView<AssessmentsController> {
  const AssessmentsPage(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<AssessmentsController>(
    () => AssessmentsController(scope.find<AppShellController>(), id),
  );
  @override
  Widget buildView(BuildContext context, AssessmentsController controller) {
    final c = controller, l = context.labels, t = context.t;
    if (!c.canLoad) {
      return Center(
        child: Text(t('Choisissez une période.', 'Select a period.')),
      );
    }
    final row = c.data == null ? null : c.item;
    return StaffLayers(
      panel: row == null ? null : _Detail(row, key: ObjectKey(row)),
      task: c.task,
      onClose: () => c.open(),
      dialog: c.data != null && c.create && c.modal == 'create'
          ? const _Editor('create')
          : null,
      onCancel: () => c.action(null),
      child: SingleChildScrollView(
        key: PageStorageKey(('assessments', id)),
        child: DeskPage(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskCollectionToolbar(
                search: _Pick(t('Période', 'Period'), c.period!['id'], {
                  for (final p in c.periods) p['id']: p['name'],
                }, (v) => c.filter(term: v)),
                filter: _Pick('Type', c.kind, {
                  for (final k in ['all', ...assessmentKinds])
                    k: l.assessment(k),
                }, (v) => c.filter(type: v)),
                summary: c.data == null
                    ? null
                    : context.labels.resultCount(c.matches.length),
                primary: c.create
                    ? FilledButton.icon(
                        onPressed: () => c.open(action: 'create'),
                        icon: const Icon(Icons.add),
                        label: Text(l.assessment('create')),
                      )
                    : null,
                resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                reset: c.kind != 'all' ? () => c.filter(type: 'all') : null,
                menu: DeskCollectionMenu(
                  label: t('Actions du tableau', 'Table actions'),
                  commands: {
                    t('Actualiser', 'Refresh'): c.refresh,
                    t('Exporter en CSV', 'Export CSV'): c.data == null
                        ? null
                        : c.export,
                  },
                ),
              ),
              result(
                context,
                c,
                (book) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.inset,
                  children: [
                    if (c.id != null && row == null) ...[
                      Text(l.assessment('unavailable')),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => c.open(),
                          child: Text(t('Retour à la liste', 'Back to list')),
                        ),
                      ),
                    ] else ...[
                      if (book.locked) Text(l.assessment('locked')),
                      if (c.matches.isEmpty)
                        Text(
                          t(
                            'Aucune évaluation pour cette sélection.',
                            'No assessments for this selection.',
                          ),
                        ),
                      for (final row in c.matches) ...[
                        const Divider(height: 1),
                        InkWell(
                          onTap: () => c.open(record: row.id),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: Desk.related,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      row.row['title'],
                                      style: context.type.titleMedium,
                                    ),
                                  ),
                                  if (c.canEdit(row))
                                    PopupMenuButton<String>(
                                      tooltip: t('Actions', 'Actions'),
                                      itemBuilder: (_) => [
                                        for (final key in ['edit', 'delete'])
                                          PopupMenuItem(
                                            value: key,
                                            child: Text(l.assessment(key)),
                                          ),
                                      ],
                                      onSelected: (v) =>
                                          c.open(record: row.id, action: v),
                                    )
                                  else
                                    const Icon(Icons.chevron_right),
                                ],
                              ),
                              DeskGroup([
                                DeskStatus(
                                  l.assessment(row.kind),
                                  tone: DeskTone.neutral,
                                ),
                                if (row.subject.isNotEmpty &&
                                    row.subject != row.row['title'])
                                  Text(catalogLabel(row.subject, l.language)),
                                if (row.date.isNotEmpty) Text(l.date(row)),
                              ]),
                              if (row.completion != null)
                                DeskGroup([
                                  Text(
                                    "${l.assessment(row.homework ? 'submissions' : 'total')} · ${row.completion}",
                                  ),
                                  if (!row.homework)
                                    Text(
                                      "${l.assessment('average')} · ${l.average(row)}",
                                    ),
                                ]),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick(this.label, this.value, this.choices, this.select);
  final String label;
  final String? value;
  final Map<String, String> choices;
  final ValueChanged<String>? select;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      decoration: InputDecoration(labelText: label),
      initialValue: choices.containsKey(value) ? value : null,
      isExpanded: true,
      itemHeight: null,
      items: [
        for (final e in choices.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: select == null
          ? null
          : (v) {
              if (v != null) select!(v);
            },
    ),
  );
}
