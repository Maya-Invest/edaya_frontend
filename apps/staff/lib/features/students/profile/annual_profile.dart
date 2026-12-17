import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../student_fields.dart';
import 'annual_profile_controller.dart';
import 'student_profile_controller.dart';

class StudentAnnualProfile extends LScopedView<AnnualProfileController> {
  const StudentAnnualProfile({super.key});
  @override
  void onConfigureScope(LevitScope scope) => scope.put<AnnualProfileController>(
    () => AnnualProfileController(scope.find<StudentProfileController>()),
  );
  @override
  Widget buildView(BuildContext context, AnnualProfileController controller) {
    final c = controller, t = context.t, labels = context.labels;
    final year = c.work.year?['name'];
    return result(context, c, (annual) {
      final statusLabel = labels.studentField('placementStatusLabel');
      final repeatLabel = labels.studentField('isRepeating');
      final status = annual.statuses[annual.row?['placementStatusId']];
      final date = c.profile.data?['enrollmentDate'];
      final facts = {
        statusLabel: ?status,
        if (annual.row?['isRepeating'] != null)
          repeatLabel: labels.studentValue(annual.row!, 'isRepeating'),
        if (date != null)
          labels.studentField('enrollmentDate'): labels.studentValue(
            c.profile.data!,
            'enrollmentDate',
          ),
      };
      Widget view(bool active) => DeskPanel(
        children: [
          DeskGroup([
            Text(
              "${t('Informations annuelles', 'Year details')} · $year",
              style: context.type.titleMedium,
            ),
            if (!(active && c.editing) &&
                !(active && c.removing) &&
                c.canManage) ...[
              TextButton(
                onPressed: () => c.profile.open('edit-annual-profile'),
                child: Text(t('Modifier', 'Edit')),
              ),
              if (annual.row != null)
                TextButton(
                  onPressed: () => c.profile.open('remove-annual-profile'),
                  child: Text(t('Supprimer', 'Remove')),
                ),
            ],
          ]),
          if ((active && c.editing)) ...[
            DropdownButtonFormField<String>(
              decoration: InputDecoration(labelText: statusLabel),
              initialValue: status == null ? null : c.status,
              isExpanded: true,
              items: [
                DropdownMenuItem(child: Text(t('Non renseigné', 'Not set'))),
                for (final e in annual.statuses.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: c.busy ? null : c.setStatus,
            ),
            DropdownButtonFormField<bool>(
              decoration: InputDecoration(labelText: repeatLabel),
              initialValue: c.repeating,
              isExpanded: true,
              items: [
                DropdownMenuItem(child: Text(t('Non renseigné', 'Not set'))),
                DropdownMenuItem(value: true, child: Text(t('Oui', 'Yes'))),
                DropdownMenuItem(value: false, child: Text(t('Non', 'No'))),
              ],
              onChanged: c.busy ? null : c.setRepeating,
            ),
          ] else ...[
            if (facts.isEmpty)
              Text(t('Aucune information annuelle.', 'No year details yet.')),
            for (final fact in facts.entries)
              Text('${fact.key} · ${fact.value}'),
            if ((active && c.removing))
              Text(
                t(
                  'Supprimer ces informations pour cette année scolaire ?',
                  'Remove these details for this school year?',
                ),
              ),
          ],
          if ((active && c.editing) || (active && c.removing)) ...[
            if (c.failed)
              Text(
                t(
                  'Échec de la mise à jour. Réessayez.',
                  'Update failed. Try again.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
            if (c.busy) const LinearProgressIndicator(),
            DeskGroup([
              TextButton(
                onPressed: c.busy ? null : c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
              FilledButton(
                onPressed: c.busy ? null : c.save,
                style: (active && c.removing)
                    ? FilledButton.styleFrom(
                        backgroundColor: context.colors.error,
                        foregroundColor: context.colors.onError,
                      )
                    : null,
                child: Text(
                  (active && c.removing)
                      ? t('Supprimer', 'Remove')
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
          if (c.editing || c.removing)
            StaffDialog(scroll: true, onDismiss: c.cancel, child: view(true)),
        ],
      );
    });
  }
}

class StudentParticipation extends LScopedView<StudentParticipationController> {
  const StudentParticipation({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<StudentParticipationController>(
        () => StudentParticipationController(
          scope.find<StudentProfileController>(),
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    StudentParticipationController controller,
  ) {
    final c = controller, t = context.t;
    String choice(Json item) => switch (c.choice(item)) {
      null => t('Aucune inscription', 'Not enrolled'),
      {'scope': 'annual'} => t('Année entière', 'Full year'),
      final row => c.periods(row),
    };
    return result(
      context,
      c,
      (_) => DeskPanel(
        children: [
          DeskCollectionToolbar(
            heading: t('Matières optionnelles', 'Optional subjects'),
            summary: context.labels.resultCount(c.offerings.length),
            primary: c.canEdit
                ? TextButton(
                    onPressed: c.edit,
                    child: Text(t('Modifier les matières', 'Change subjects')),
                  )
                : null,
          ),
          if (c.offerings.isEmpty)
            Text(
              t(
                'Aucune matière optionnelle dans cette classe.',
                'No optional subjects in this class.',
              ),
            ),
          for (final item in c.offerings)
            Text('${item['name']} · ${choice(item)}'),
        ],
      ),
    );
  }
}
