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
        title: t('Affectations des enseignants', 'Teacher assignments'),
        primary: DeskGroup([
          TextButton.icon(
            onPressed: c.tools,
            icon: const Icon(Icons.arrow_back),
            label: Text(t('Outils', 'Tools')),
          ),
          if (c.manage && !c.editor && c.data != null)
            FilledButton.icon(
              onPressed: c.open,
              icon: const Icon(Icons.add),
              label: Text(t('Ajouter une affectation', 'Add assignment')),
            ),
        ]),
        body: result(context, c, (data) {
          if (c.editor) {
            return AssignmentEditor(c, key: ValueKey(c.targeted?['id']));
          }
          final teachers = c.teacherLabels, results = c.results;
          Widget filter(String key, String all, Map<String, String> options) {
            final value = c.filter(key);
            return DropdownButtonFormField<String>(
              key: ValueKey((key, value)),
              initialValue: options.containsKey(value) ? value : 'all',
              isExpanded: true,
              items: [
                DropdownMenuItem(value: 'all', child: Text(all)),
                for (final item in options.entries)
                  DropdownMenuItem(
                    value: item.key,
                    child: Text(item.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (next) => c.apply(key, next),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  final width =
                      box.maxWidth > 790 &&
                          MediaQuery.textScalerOf(context).scale(14) < 18
                      ? (box.maxWidth - Desk.inset * 2) / 3
                      : box.maxWidth;
                  return Wrap(
                    spacing: Desk.inset,
                    runSpacing: Desk.related,
                    children: [
                      SizedBox(
                        width: width,
                        child: DeskSearchField(
                          field: c.search,
                          label: t(
                            'Rechercher une affectation',
                            'Search assignments',
                          ),
                          onChanged: c.type,
                          submit: (_) => c.apply(),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: filter(
                          'class',
                          t('Toutes les classes', 'All classes'),
                          data.classes,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: filter(
                          'teacher',
                          t('Tous les enseignants', 'All teachers'),
                          teachers,
                        ),
                      ),
                    ],
                  );
                },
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
                          c.filter('teacher') == entry.key
                              ? t('Voir le profil', 'View profile')
                              : teachers[entry.key]!,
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
                                if (c.filter('class') != c.group(row))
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
