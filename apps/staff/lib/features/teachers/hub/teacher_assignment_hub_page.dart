import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../teacher_assignments.dart';
import 'teacher_assignment_hub_controller.dart';

class TeacherAssignmentHubPage
    extends LScopedView<TeacherAssignmentHubController> {
  const TeacherAssignmentHubPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherAssignmentHubController>(
        () => TeacherAssignmentHubController(scope.find<AppShellController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherAssignmentHubController controller,
  ) {
    final c = controller, t = context.t;
    if (!c.canLoad) {
      return Center(
        child: Text(
          c.work.yearId == null
              ? t('Choisissez une année scolaire.', 'Choose a school year.')
              : t('Accès refusé', 'Access denied'),
        ),
      );
    }
    return SingleChildScrollView(
      key: PageStorageKey((hubPath, c.editor, c.removing)),
      child: DeskPage(
        body: result(context, c, (data) {
          if (c.editor) {
            return AssignmentEditor(c, key: ValueKey(c.targeted?['id']));
          }
          final teachers = c.teacherLabels, results = c.results;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskCollectionToolbar(
                resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                reset: c.activeFilterCount > 0 ? c.resetFilters : null,
                menu: DeskCollectionMenu(
                  label: t('Actions du tableau', 'Table actions'),
                  commands: {t('Outils', 'Tools'): c.tools},
                ),
                primary: c.manage && c.data != null
                    ? FilledButton.icon(
                        onPressed: c.open,
                        icon: const Icon(Icons.add),
                        label: Text(
                          t('Ajouter une affectation', 'Add assignment'),
                        ),
                      )
                    : null,
                search: DeskSearchField(
                  field: c.search,
                  label: t('Rechercher une affectation', 'Search assignments'),
                  onChanged: c.type,
                  submit: (_) => c.apply(),
                ),
                filter: DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.activeFilterCount,
                  children: [
                    for (final (key, label, all, options) in [
                      (
                        'class',
                        t('Classe', 'Class'),
                        t('Toutes les classes', 'All classes'),
                        data.classes,
                      ),
                      (
                        'teacher',
                        t('Enseignant', 'Teacher'),
                        t('Tous les enseignants', 'All teachers'),
                        teachers,
                      ),
                    ])
                      DeskFilterChoice(
                        label: label,
                        value: c.filter(key),
                        values: {'': all, ...options},
                        onChanged: (value) => c.apply(key, value),
                      ),
                  ],
                ),
                summary: context.labels.resultCount(
                  results.values.expand((rows) => rows).length,
                ),
              ),
              if (results.isEmpty)
                Text(
                  t(
                    'Aucune affectation correspondante.',
                    'No matching assignments.',
                  ),
                ),
              for (final entry in results.entries)
                DeskPanel(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => c.profile(entry.key),
                        child: Text(
                          teachers[entry.key]!,
                          style: context.type.titleMedium,
                        ),
                      ),
                    ),
                    for (final row in entry.value)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              [
                                data.classes[c.group(row)] ??
                                    t(
                                      'Classe à accès limité',
                                      'Restricted class',
                                    ),
                                row['kind'] == 'homeroom'
                                    ? t('Professeur principal', 'Homeroom')
                                    : c.subject(row) ?? t('Matière', 'Subject'),
                                if (row['responsibility'] != c.subject(row))
                                  row['responsibility'],
                              ].whereType<String>().join(' · '),
                            ),
                          ),
                          if (c.manage)
                            IconButton(
                              tooltip: t(
                                'Retirer l’affectation',
                                'Remove assignment',
                              ),
                              onPressed: () => c.open(row),
                              icon: const Icon(Icons.delete_outline),
                            ),
                        ],
                      ),
                  ],
                ),
            ],
          );
        }),
      ),
    );
  }
}
