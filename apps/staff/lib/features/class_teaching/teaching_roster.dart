import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/students/subject_selection_page.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_teaching_controller.dart';
import 'teaching_roster_controller.dart';
import 'teaching_subject.dart';

class TeachingRoster extends LScopedView<TeachingRosterController> {
  const TeachingRoster(this.item, this.at, this.picking, {super.key});
  final TeachingSubject item;
  final String? at;
  final bool picking;
  @override
  List<Object?> get args => [item, at, picking];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeachingRosterController>(
        () => TeachingRosterController(
          scope.find<ClassTeachingController>(),
          item,
          at,
          picking,
        ),
      );
  @override
  Widget buildView(BuildContext context, TeachingRosterController controller) {
    final c = controller, t = context.t;
    if (!c.canLoad) return Text(t('Accès refusé.', 'Access denied.'));
    return result(
      context,
      c,
      (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          if (c.editing)
            StaffDialog(
              assistant: true,
              onDismiss: c.dismiss,
              child: SubjectSelectionPage(roster: c),
            ),
          if (picking) ...[
            Text(
              t(
                'Choisissez les élèves inscrits actuellement.',
                'Select currently enrolled students.',
              ),
              style: context.type.titleMedium,
            ),
            DeskGroup([
              TextButton(
                onPressed: c.dismiss,
                child: Text(t('Annuler', 'Cancel')),
              ),
              if (data.students.isNotEmpty)
                TextButton(
                  onPressed: () => c.choose(null),
                  child: Text(
                    c.allSelected
                        ? t('Tout désélectionner', 'Clear selection')
                        : t('Tout sélectionner', 'Select all'),
                  ),
                ),
              FilledButton(
                onPressed: c.anySelected ? c.proceed : null,
                child: Text(t('Continuer', 'Continue')),
              ),
            ]),
          ] else
            DeskCollectionToolbar(
              summary: data.unavailable
                  ? null
                  : t(
                      'Effectif · ${data.students.length}',
                      'Enrolled · ${data.students.length}',
                    ),
              resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
              reset: c.at != null ? c.resetDate : null,
              filter: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(
                  t(
                    'Au ${SchoolDates.displayDate(c.day, 'fr')}',
                    'As of ${c.day}',
                  ),
                ),
                onPressed: () async {
                  final day = await showDatePicker(
                    context: context,
                    initialDate: SchoolDates.parse(c.day),
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2199, 12, 31),
                  );
                  c.selectDate(day);
                },
              ),
              primary: c.canManage
                  ? FilledButton(
                      onPressed: c.manage,
                      child: Text(
                        t('Gérer les inscriptions', 'Manage participation'),
                      ),
                    )
                  : null,
            ),
          if (data.unavailable)
            Text(
              t(
                'Historique indisponible à cette date.',
                'Historical enrollment is unavailable for this date.',
              ),
            )
          else if (data.students.isEmpty)
            Text(t('Aucun élève inscrit.', 'No students enrolled.'))
          else
            DeskPanel(
              children: [
                if (picking)
                  Text(
                    t(
                      'Effectif · ${data.students.length}',
                      'Enrolled · ${data.students.length}',
                    ),
                    style: context.type.titleMedium,
                  ),
                for (final student in data.students)
                  if (picking)
                    CheckboxListTile(
                      title: Text(c.label(student)),
                      value: c.checked(student['id']),
                      onChanged: (_) => c.choose(student['id']),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Desk.micro),
                      child: Text(c.label(student)),
                    ),
              ],
            ),
        ],
      ),
    );
  }
}
