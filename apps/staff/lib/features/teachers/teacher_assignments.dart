import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_assignments_controller.dart';

class TeacherAssignments extends LScopedView<TeacherAssignmentsController> {
  const TeacherAssignments({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherAssignmentsController>(
        () => TeacherAssignmentsController(
          scope.find<TeacherProfileController>(),
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherAssignmentsController controller,
  ) {
    final t = context.t, c = controller;
    return result(context, c, (data) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (c.editor)
            StaffDialog(
              scroll: true,
              onDismiss: c.profile.dismiss,
              child: AssignmentEditor(c),
            ),
          if (c.request && !c.editor) ...[
            Text(
              t(
                'Affectation introuvable. Sélectionnez une ligne pour continuer.',
                'Assignment unavailable. Choose a row to continue.',
              ),
            ),
            DeskGroup([
              TextButton(
                onPressed: c.profile.dismiss,
                child: Text(t('Fermer', 'Close')),
              ),
            ]),
          ],
          DeskCollectionToolbar(
            summary: context.labels.resultCount(
              data.groups.values.expand((rows) => rows).length,
            ),
            primary: c.manage
                ? FilledButton.icon(
                    onPressed: c.edit,
                    icon: const Icon(Icons.add),
                    label: Text(t('Ajouter une affectation', 'Add assignment')),
                  )
                : null,
          ),
          if (data.groups.isEmpty)
            Text(
              t(
                'Aucune affectation cette année.',
                'No assignments this school year.',
              ),
            ),
          for (final entry in data.groups.entries) ...[
            DeskGroup([
              Text(
                data.classes[entry.key] ??
                    t('Classe à accès limité', 'Restricted class'),
                style: context.type.titleMedium,
              ),
              if (c.hasTimetable(entry.key))
                TextButton(
                  onPressed: () => c.plan(entry.key),
                  child: Text(t('Emploi du temps', 'Timetable')),
                ),
            ]),
            for (final row in entry.value)
              DeskGroup([
                Text(_summary(context, c, row)),
                if (c.manage) ...[
                  TextButton(
                    onPressed: () => c.edit(row),
                    child: Text(t('Modifier l’affectation', 'Edit assignment')),
                  ),
                  IconButton(
                    tooltip: t('Retirer l’affectation', 'Remove assignment'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => c.remove(row),
                  ),
                ],
              ]),
            const Divider(),
          ],
        ],
      );
    });
  }
}

String _summary(BuildContext context, AssignmentsList list, Json row) {
  final t = context.t;
  final role = row['kind'] == 'homeroom'
      ? t('Professeur principal', 'Homeroom')
      : list.subject(row) ?? t('Matière', 'Subject');
  String date(String key) => SchoolDates.displayDate(
    row[key].toString().split('T').first,
    context.labels.language,
  );
  return [
    role,
    if (row['responsibility'] != role) row['responsibility'],
    row['status'] == 'ended' ? t('Terminée', 'Ended') : t('Active', 'Active'),
    if (row['startsAt'] != null)
      t('Du ${date("startsAt")}', 'From ${date("startsAt")}'),
    if (row['endsAt'] != null)
      t('Au ${date("endsAt")}', 'Until ${date("endsAt")}'),
  ].whereType<String>().join(' · ');
}

class AssignmentEditor extends LScopedView<AssignmentEditorController> {
  const AssignmentEditor(this.list, {super.key});
  final AssignmentsList list;
  @override
  void onConfigureScope(LevitScope scope) => scope
      .put<AssignmentEditorController>(() => AssignmentEditorController(list));
  @override
  Widget buildView(
    BuildContext context,
    AssignmentEditorController controller,
  ) {
    final c = controller, t = context.t;
    Widget choice(String label, bool selected, VoidCallback onSelect) =>
        ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: c.locked ? null : (_) => onSelect(),
        );
    Widget field(TextEditingController field, String label, {String? hint}) =>
        TextField(
          controller: field,
          readOnly: c.locked,
          decoration: InputDecoration(labelText: label, hintText: hint),
        );
    final hint = t('JJ/MM/AAAA', 'YYYY-MM-DD');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          c.deleting
              ? t('Retirer cette affectation ?', 'Remove this assignment?')
              : c.creating
              ? t('Nouvelle affectation', 'New assignment')
              : t('Modifier l’affectation', 'Edit assignment'),
          style: context.type.titleMedium,
        ),
        if (c.deleting) ...[
          Text(
            [
              c.teachers?[c.teacherId],
              c.classes[c.group],
              _summary(context, c.list, c.row),
            ].whereType<String>().join(' · '),
          ),
        ] else if (c.classes.isEmpty)
          Text(
            t(
              'Aucune classe accessible pour cette année.',
              'No accessible classes this year.',
            ),
          )
        else ...[
          if (c.teachers case final teachers?)
            DropdownButtonFormField<String>(
              initialValue: c.teacherId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: t('Enseignant', 'Teacher'),
              ),
              items: [
                for (final item in teachers.entries)
                  DropdownMenuItem(value: item.key, child: Text(item.value)),
              ],
              onChanged: c.locked ? null : c.chooseTeacher,
            ),
          DeskGroup([
            choice(
              t('Matière', 'Subject'),
              !c.homeroom,
              () => c.setKind(false),
            ),
            choice(
              t('Professeur principal', 'Homeroom'),
              c.homeroom,
              () => c.setKind(true),
            ),
          ]),
          DropdownButtonFormField<String>(
            initialValue: c.classes.containsKey(c.group) ? c.group : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: t('Classe', 'Class')),
            items: [
              for (final entry in c.classes.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: c.locked ? null : c.select,
          ),
          if (!c.homeroom && c.group.isNotEmpty) ...[
            if (c.choices.isEmpty)
              Text(
                t(
                  'Aucune matière accessible pour cette classe.',
                  'No accessible subjects for this class.',
                ),
              )
            else
              Wrap(
                spacing: Desk.related,
                runSpacing: Desk.micro,
                children: [
                  for (final entry in c.choices.entries)
                    FilterChip(
                      label: Text(entry.value),
                      selected: c.subjects.contains(entry.key),
                      onSelected: c.locked ? null : (_) => c.toggle(entry.key),
                    ),
                ],
              ),
          ],
          field(c.responsibility, t('Responsabilité', 'Responsibility')),
          if (c.teachers == null)
            DeskGroup([
              choice(t('Active', 'Active'), !c.ended, () => c.setEnded(false)),
              choice(t('Terminée', 'Ended'), c.ended, () => c.setEnded(true)),
            ]),
          field(c.starts, t('Date de début', 'Start date'), hint: hint),
          field(c.ends, t('Date de fin', 'End date'), hint: hint),
        ],
        if (c.issue case final issue?)
          Text(switch (issue) {
            AssignmentIssue.target => t(
              'Choisissez une classe et les matières à affecter.',
              'Select a class and the subjects to assign.',
            ),
            AssignmentIssue.dates => t(
              'Vérifiez les dates et leur ordre.',
              'Check the dates and their order.',
            ),
            AssignmentIssue.ended => t(
              'Renseignez la date de fin.',
              'Enter the end date.',
            ),
            AssignmentIssue.duplicate => t(
              'Cette affectation existe déjà pour ces dates.',
              'This assignment already exists for these dates.',
            ),
          }, style: TextStyle(color: context.colors.error)),
        if (c.failure != null)
          Text(
            c.saved.isEmpty
                ? t(
                    'Échec de l’enregistrement. Vérifiez les données et réessayez.',
                    'Save failed. Check the details and try again.',
                  )
                : t(
                    'Déjà enregistré : ${c.saved.map((id) => c.choices[id]).join(", ")}. Seules les matières restantes seront réessayées.',
                    'Saved ${c.saved.map((id) => c.choices[id]).join(", ")}. Only remaining subjects will be retried.',
                  ),
            style: TextStyle(color: context.colors.error),
          ),
        if (c.saving) const LinearProgressIndicator(),
        DeskGroup([
          TextButton(
            onPressed: c.saving ? null : c.cancel,
            child: Text(t('Annuler', 'Cancel')),
          ),
          if (c.deleting || c.classes.isNotEmpty)
            FilledButton(
              onPressed: c.saving
                  ? null
                  : () => c.submit(context.labels.language),
              child: Text(
                c.deleting
                    ? t('Retirer', 'Remove')
                    : c.saved.isNotEmpty
                    ? t('Réessayer', 'Retry')
                    : t('Enregistrer', 'Save'),
              ),
            ),
        ]),
      ],
    );
  }
}
