import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_availability_controller.dart';
import 'teacher_fields.dart';

class TeacherAvailability extends LScopedView<TeacherAvailabilityController> {
  const TeacherAvailability({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherAvailabilityController>(
        () => TeacherAvailabilityController(
          scope.find<TeacherProfileController>(),
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherAvailabilityController controller,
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
              child: const _RuleEditor(),
            ),
          DeskCollectionToolbar(
            summary: context.labels.resultCount(data.length),
            primary: c.manage
                ? FilledButton.icon(
                    icon: const Icon(Icons.add),
                    onPressed: c.busy ? null : c.edit,
                    label: Text(
                      t('Ajouter une indisponibilité', 'Add unavailability'),
                    ),
                  )
                : null,
          ),
          if (c.failed)
            Text(
              t(
                'Modification impossible. Réessayez.',
                'Change failed. Try again.',
              ),
              style: TextStyle(color: context.colors.error),
            ),
          if (c.busy) const LinearProgressIndicator(),
          if (data.isEmpty)
            Text(
              t(
                'Aucune indisponibilité pour cette année.',
                'No unavailability for this school year.',
              ),
            ),
          for (final type in ['weekly', 'one_off'])
            if (c.rules(type).isNotEmpty) ...[
              Text(
                type == 'weekly'
                    ? t('Chaque semaine', 'Weekly')
                    : t('Exceptions ponctuelles', 'One-off exceptions'),
                style: context.type.titleMedium,
              ),
              for (final rule in c.rules(type)) ...[
                Text(context.labels.ruleSummary(rule)),
                DeskGroup([
                  if (rule['isActive'] == false)
                    Text(t('Désactivée', 'Disabled')),
                  if (c.manage) ...[
                    TextButton(
                      onPressed: c.busy ? null : () => c.edit(rule),
                      child: Text(t('Modifier la règle', 'Edit rule')),
                    ),
                    TextButton(
                      onPressed: c.busy ? null : () => c.toggle(rule),
                      child: Text(
                        rule['isActive'] == false
                            ? t('Activer', 'Enable')
                            : t('Désactiver', 'Disable'),
                      ),
                    ),
                    IconButton(
                      tooltip: t('Supprimer la règle', 'Delete rule'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: c.busy ? null : () => c.remove(rule),
                    ),
                  ],
                ]),
                const Divider(),
              ],
            ],
        ],
      );
    });
  }
}

class _RuleEditor extends LScopedView<RuleEditorController> {
  const _RuleEditor();
  @override
  void onConfigureScope(LevitScope scope) => scope.put<RuleEditorController>(
    () => RuleEditorController(scope.find<TeacherAvailabilityController>()),
  );
  @override
  Widget buildView(BuildContext context, RuleEditorController controller) {
    final c = controller, t = context.t;
    Widget input(String key, String label, [String? hint]) => TextField(
      key: ValueKey(key),
      controller: c.fields[key],
      readOnly: c.saving,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
    Widget pair(Widget a, Widget b) => LayoutBuilder(
      builder: (context, box) {
        final split =
            box.maxWidth > Desk.phone &&
            MediaQuery.textScalerOf(context).scale(14) <= 16;
        return Wrap(
          spacing: Desk.inset,
          runSpacing: Desk.inset,
          children: [
            for (final field in [a, b])
              SizedBox(
                width: split ? (box.maxWidth - Desk.inset) / 2 : box.maxWidth,
                child: field,
              ),
          ],
        );
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (c.deleting) ...[
          Text(
            t('Supprimer cette indisponibilité ?', 'Delete this rule?'),
            style: context.type.titleMedium,
          ),
          Text(context.labels.ruleSummary(c.row)),
        ] else ...[
          DeskGroup([
            for (final weekly in [true, false])
              ChoiceChip(
                label: Text(
                  weekly
                      ? t('Chaque semaine', 'Weekly')
                      : t('Ponctuelle', 'One-off'),
                ),
                selected: c.weekly == weekly,
                onSelected: c.saving ? null : (_) => c.recurrence(weekly),
              ),
          ]),
          if (c.weekly)
            DropdownButtonFormField<String>(
              initialValue: c.day,
              isExpanded: true,
              onChanged: c.saving ? null : c.weekday,
              decoration: InputDecoration(labelText: t('Jour', 'Weekday')),
              items: [
                for (final day in weekdays)
                  DropdownMenuItem(
                    value: day,
                    child: Text(context.labels.teacherField(day)),
                  ),
              ],
            ),
          pair(
            input(
              c.weekly ? 'from' : 'firstDate',
              t('Date de début', 'Start date'),
              '2026-09-01',
            ),
            input(
              c.weekly ? 'until' : 'lastDate',
              t('Date de fin', 'End date'),
              '2027-06-30',
            ),
          ),
          pair(
            input(
              c.weekly ? 'startTime' : 'firstTime',
              t('Début · UTC', 'Starts · UTC'),
              '08:00',
            ),
            input(
              c.weekly ? 'endTime' : 'lastTime',
              t('Fin · UTC', 'Ends · UTC'),
              '09:00',
            ),
          ),
          input('reason', t('Motif facultatif', 'Optional reason')),
          if (c.issue case final issue?)
            Text(switch (issue) {
              RuleIssue.dates => t(
                'Vérifiez les dates et leur ordre.',
                'Check dates and their order.',
              ),
              RuleIssue.times => t(
                'Utilisez HH:MM avec une fin après le début.',
                'Use HH:MM with an end after the start.',
              ),
              RuleIssue.outside => t(
                'La règle doit couvrir une partie de cette année.',
                'The rule must overlap the selected school year.',
              ),
            }, style: TextStyle(color: context.colors.error)),
        ],
        if (c.saving) const LinearProgressIndicator(),
        if (c.failure != null)
          Text(
            c.failure == 409
                ? t('Conflit de calendrier.', 'Schedule conflict.')
                : t(
                    'Modification impossible. Réessayez.',
                    'Change failed. Try again.',
                  ),
            style: TextStyle(color: context.colors.error),
          ),
        DeskGroup([
          TextButton(
            onPressed: c.saving ? null : c.cancel,
            child: Text(t('Annuler', 'Cancel')),
          ),
          FilledButton(
            onPressed: c.saving
                ? null
                : () => c.submit(context.labels.language),
            child: Text(
              c.deleting ? t('Supprimer', 'Delete') : t('Enregistrer', 'Save'),
            ),
          ),
        ]),
      ],
    );
  }
}
