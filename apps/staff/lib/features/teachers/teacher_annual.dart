import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_annual_controller.dart';
import 'teacher_fields.dart';
import 'teacher_profile_controller.dart';

class TeacherAnnual extends LScopedView<TeacherAnnualController> {
  const TeacherAnnual(this.mode, {super.key});
  final String? mode;
  @override
  List<Object?> get args => [mode];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<TeacherAnnualController>(
    () => TeacherAnnualController(scope.find<TeacherProfileController>()),
  );
  @override
  Widget buildView(BuildContext context, TeacherAnnualController controller) {
    final c = controller, t = context.t, label = context.labels.teacherField;
    return result(context, c, (data) {
      Widget view(bool active) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          DeskGroup([
            Text(
              t('Informations annuelles', 'Annual information'),
              style: context.type.titleMedium,
            ),
            if (c.canWrite &&
                !(active && c.deleting) &&
                !(active && c.editing)) ...[
              TextButton(
                onPressed: () => c.profile.openAction('edit-annual-profile'),
                child: Text(t('Modifier l’année', 'Edit annual details')),
              ),
              if (data.record != null)
                TextButton(
                  onPressed: () =>
                      c.profile.openAction('remove-annual-profile'),
                  child: Text(t('Retirer', 'Remove')),
                ),
            ],
          ]),
          if ((active && c.editing)) ...[
            if (data.labels.isNotEmpty) ...[
              Text(label('declaredDisciplines')),
              Wrap(
                spacing: Desk.related,
                runSpacing: Desk.micro,
                children: [
                  for (final e in data.labels.entries)
                    FilterChip(
                      selected: c.ids.contains(e.key),
                      onSelected: c.saving ? null : (_) => c.toggle(e.key),
                      label: Text(e.value),
                    ),
                ],
              ),
            ],
            TextField(
              controller: c.hours,
              readOnly: c.saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: label('declaredHours')),
            ),
            DropdownButtonFormField<String>(
              initialValue: c.period,
              isExpanded: true,
              decoration: InputDecoration(labelText: label('hoursPeriod')),
              items: [
                for (final k in periodKeys)
                  DropdownMenuItem(value: k, child: Text(label(k))),
              ],
              onChanged: c.saving ? null : c.choose,
            ),
            if (c.period == 'other')
              TextField(
                controller: c.label,
                readOnly: c.saving,
                decoration: InputDecoration(
                  labelText: t('Précisez la période', 'Specify period'),
                ),
              ),
            if (c.invalid)
              Text(
                t(
                  'Vérifiez les heures et précisez la période choisie.',
                  'Check the hours and enter a period if you selected Other.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
          ] else if ((active && c.deleting))
            Text(
              t(
                'Retirer les informations de cette année uniquement ?',
                'Remove details for this school year only?',
              ),
            )
          else if (c.disciplines.isEmpty &&
              c.initialHours.isEmpty &&
              c.initialPeriod == 'unspecified')
            Text(
              t(
                'Aucune information pour cette année.',
                'No details for this school year.',
              ),
            )
          else ...[
            if (c.disciplines.isNotEmpty)
              Text('${label('declaredDisciplines')} · ${c.disciplines}'),
            if (c.initialHours.isNotEmpty || c.initialPeriod != 'unspecified')
              Text(
                [
                  label('declaredHours'),
                  if (c.initialHours.isNotEmpty) c.initialHours,
                  c.period == 'other' ? c.initialLabel : label(c.period),
                ].join(' · '),
              ),
          ],
          if ((active && c.editing) || (active && c.deleting)) ...[
            if (c.saving) const LinearProgressIndicator(),
            if (c.failure != null)
              Text(
                t(
                  'Modification impossible. Réessayez.',
                  'Could not save changes. Try again.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
            DeskGroup([
              TextButton(
                onPressed: c.saving ? null : c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
              FilledButton(
                onPressed: c.saving ? null : c.submit,
                child: Text(
                  (active && c.deleting)
                      ? t('Confirmer le retrait', 'Confirm removal')
                      : t('Enregistrer', 'Save'),
                ),
              ),
            ]),
          ],
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          view(false),
          if (c.editing || c.deleting)
            StaffDialog(scroll: true, onDismiss: c.cancel, child: view(true)),
        ],
      );
    });
  }
}
