import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'students_controller.dart';
import 'profile/student_profile_controller.dart';
import 'subject_selection_controller.dart';

class SubjectSelectionPage extends LScopedView<SubjectSelectionController> {
  const SubjectSelectionPage({super.key, this.profile, this.roster});
  final ClassSubjectSelection? roster;
  final StudentProfileController? profile;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => roster != null
          ? SubjectSelectionController.forRoster(roster!)
          : SubjectSelectionController(
              scope.find<StudentsController>(),
              profile: profile,
            ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    SubjectSelectionController controller,
  ) {
    final c = controller;
    final t = context.t;
    String label(SubjectChoice? choice) => switch (choice?.scope) {
      'none' => t('Aucune inscription', 'Not enrolled'),
      'annual' => t('Année entière', 'Full year'),
      'periods' =>
        c.data!.periods
            .where((p) => choice!.periods.contains(p['id']))
            .map((p) => p['name'])
            .join(', '),
      _ => t('Choix différents', 'Mixed participation'),
    };
    Widget offering(Json row) {
      final String id = row['id'];
      final choice = c.draft(id);
      final previous = c.common(id);
      return DeskPanel(
        children: [
          Text(row['name'], style: context.type.titleMedium),
          Text(label(previous)),
          DeskGroup([
            ChoiceChip(
              label: Text(t('Conserver', 'Keep')),
              selected: choice == null,
              onSelected: (_) => c.choose(id, null),
            ),
            ChoiceChip(
              label: Text(t('Année entière', 'Full year')),
              selected: choice?.scope == 'annual',
              onSelected: (_) => c.choose(id, const SubjectChoice('annual')),
            ),
            ChoiceChip(
              label: Text(t('Retirer', 'Withdraw')),
              selected: choice?.scope == 'none',
              onSelected: (_) => c.choose(id, const SubjectChoice('none')),
            ),
          ]),
          DeskGroup([
            for (final period in c.data!.periods)
              if (c.completed.contains(period['id']))
                Text(
                  t(
                    '${period['name']} · terminé',
                    '${period['name']} · completed',
                  ),
                )
              else
                FilterChip(
                  label: Text(period['name']),
                  selected: choice?.periods.contains(period['id']) == true,
                  onSelected: (_) => c.togglePeriod(id, period['id']),
                ),
          ]),
        ],
      );
    }

    final message = switch (c.issue) {
      SubjectIssue.denied => t('Accès refusé.', 'Access denied.'),
      SubjectIssue.stale => t(
        'Les inscriptions ont changé. Actualisez avant de refaire votre choix.',
        'Enrollments changed. Reload before making a new selection.',
      ),
      SubjectIssue.failed => t(
        'Enregistrement impossible. Réessayez.',
        'Could not save. Try again.',
      ),
      _ => null,
    };
    final changes = c.operations;
    final withdrawn = changes
        .where((op) => op['selection']['scope'] == 'none')
        .length;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: Focus(
        autofocus: true,
        child: StaffScrollPage(
          child: DeskPage(
            title: t('Matières optionnelles', 'Optional subjects'),
            reading: true,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                if (!c.canLoad)
                  Text(
                    t(
                      'Sélectionnez à nouveau des élèves inscrits dans une même classe.',
                      'Reselect students enrolled in a single class.',
                    ),
                  )
                else
                  result(
                    context,
                    c,
                    (data) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Desk.inset,
                      children: [
                        Text(
                          [
                            c.className,
                            c.work.year?['name'],
                          ].whereType<String>().join(' · '),
                          style: context.type.titleMedium,
                        ),
                        Text(c.students.map(name).join(', ')),
                        if (data.offerings.isEmpty)
                          Text(
                            t(
                              'Aucune matière optionnelle dans cette classe.',
                              'No optional subjects for this class.',
                            ),
                          ),
                        for (final row in data.offerings) offering(row),
                      ],
                    ),
                  ),
                if (changes.isNotEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      changes.length > 500
                          ? t(
                              'Limite de 500 modifications. Réduisez la sélection.',
                              'Limit of 500 changes. Reduce the selection.',
                            )
                          : t(
                              '${changes.length} modifications · $withdrawn retraits',
                              '${changes.length} changes · $withdrawn withdrawals',
                            ),
                    ),
                  ),
                if (message != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: TextStyle(color: context.colors.error),
                    ),
                  ),
                if (c.saving) const LinearProgressIndicator(),
                DeskGroup([
                  TextButton(
                    onPressed: c.saving ? null : c.close,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  if (c.issue == SubjectIssue.stale)
                    OutlinedButton(
                      onPressed: c.reload,
                      child: Text(t('Actualiser', 'Reload')),
                    )
                  else if (c.canLoad)
                    FilledButton(
                      onPressed: c.ready ? c.save : null,
                      child: Text(t('Enregistrer', 'Save')),
                    ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
