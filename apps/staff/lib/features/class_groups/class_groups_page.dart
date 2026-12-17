import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/grade_levels/grade_level.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_controller.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_page.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'class_editor_controller.dart';
import 'class_assignments.dart';
import 'class_profile_controller.dart';
import 'class_groups_controller.dart';

class ClassGroupsPage extends LView<AppShellController> {
  const ClassGroupsPage({super.key});
  static Widget forLevel(GradeLevel level) =>
      _ClassList(level, key: ValueKey(level.id));
  @override
  Widget buildView(BuildContext context, AppShellController controller) =>
      const GradeLevelsPage(childBuilder: forLevel);
}

class _ClassList extends LScopedView<ClassGroupsController> {
  const _ClassList(this.level, {super.key});
  final GradeLevel level;
  @override
  List<Object?> get args => [level];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => ClassGroupsController(scope.find<GradeLevelsController>(), level),
    );
  }

  @override
  Widget buildView(BuildContext context, ClassGroupsController controller) {
    final c = controller;
    final t = context.t;
    final theme = Theme.of(context);
    if (!c.here) return Text(t('Accès refusé', 'Access denied'));
    Widget? editor;
    if (c.creating || c.editing) {
      editor = c.canCreate
          ? _Editor(
              c.editing ? c.selected : null,
              key: ValueKey(c.editing ? c.selected!.id : null),
            )
          : DeskGroup([
              Text(
                c.editing
                    ? t('Modification indisponible.', 'Editing unavailable.')
                    : t('Création indisponible.', 'Creation unavailable.'),
              ),
              TextButton(
                onPressed: c.closeEditor,
                child: Text(t('Retour', 'Back')),
              ),
            ]);
    }
    final group = c.selected;
    final rows = c.matches;
    final showCount = c.visible('count');
    final showAttendance = c.visible('attendance');
    final counts = showCount ? c.counts : const <String, int>{};
    final count = t('Élèves', 'Students');
    final attendance = t('Présences', 'Attendance');
    final name = t('Classe', 'Class');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (group != null)
          StaffDialog(
            panel: true,
            onDismiss: c.back,
            child: _Profile(group, key: ValueKey(group.id)),
          ),
        if (editor != null)
          StaffDialog(scroll: true, onDismiss: c.closeEditor, child: editor),
        DeskCollectionToolbar(
          search: DeskSearchField(
            field: c.search,
            label: t('Rechercher une classe', 'Find a class'),
            onChanged: c.type,
            submit: c.submit,
          ),
          summary: context.labels.resultCount(rows.length),
          primary: c.canCreate
              ? FilledButton.icon(
                  onPressed: c.create,
                  icon: const Icon(Icons.add, size: Desk.icon),
                  label: Text(t('Ajouter une classe', 'Add class')),
                )
              : null,
          menu: PopupMenuButton<String>(
            tooltip: t('Actions du tableau', 'Table actions'),
            icon: const Icon(Icons.more_horiz),
            onSelected: (key) => key == 'export' ? c.export() : c.toggle(key),
            itemBuilder: (_) => [
              if (rows.isNotEmpty)
                PopupMenuItem(
                  value: 'export',
                  child: Text(t('Exporter en CSV', 'Export CSV')),
                ),
              for (final field in {
                'count': count,
                'attendance': attendance,
              }.entries)
                CheckedPopupMenuItem(
                  value: field.key,
                  checked: c.visible(field.key),
                  child: Text(field.value),
                ),
            ],
          ),
        ),
        if (c.exported != null)
          Semantics(
            liveRegion: true,
            child: Text(
              c.exported!
                  ? t('Fichier CSV préparé.', 'CSV prepared.')
                  : t('Export impossible.', 'Export failed.'),
            ),
          ),
        if (rows.isEmpty)
          Text(
            c.groups.isEmpty
                ? t(
                    'Aucune classe pour ce niveau.',
                    'No classes for this grade level.',
                  )
                : t('Aucune classe trouvée.', 'No matching classes.'),
          )
        else
          LayoutBuilder(
            builder: (context, box) {
              final compact =
                  box.maxWidth < Desk.maxForm ||
                  MediaQuery.textScalerOf(context).scale(14) > 16;
              Widget cells(Widget title, Widget size, Widget mode) => Row(
                spacing: Desk.inset,
                children: [
                  Expanded(flex: 4, child: title),
                  if (showCount) Expanded(flex: 2, child: size),
                  if (showAttendance) Expanded(flex: 3, child: mode),
                ],
              );
              Widget row(ClassGroup group) {
                final value = counts[group.id]?.toString() ?? '—';
                final mode = group.daily
                    ? t('Par jour', 'Daily')
                    : t('Par séance', 'Per session');
                final title = Text(
                  group.name,
                  style: theme.textTheme.titleMedium,
                );
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: Desk.related),
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: Desk.micro,
                          children: [
                            title,
                            DeskGroup([
                              if (showCount) Text('$count · $value'),
                              if (showAttendance) Text('$attendance · $mode'),
                            ]),
                          ],
                        )
                      : cells(title, Text(value), Text(mode)),
                );
              }

              return DeskPanel(
                children: [
                  if (!compact) ...[
                    cells(Text(name), Text(count), Text(attendance)),
                    const Divider(height: 1),
                  ],
                  for (final (index, group) in rows.indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    InkWell(
                      onTap: () => c.open(group),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: Desk.target,
                        ),
                        child: Row(
                          spacing: Desk.related,
                          children: [
                            Expanded(child: row(group)),
                            Icon(
                              Icons.chevron_right,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
      ],
    );
  }
}

class _Editor extends LScopedView<ClassEditorController> {
  const _Editor(this.group, {super.key});
  final ClassGroup? group;
  @override
  List<Object?> get args => [group];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => ClassEditorController(
        scope.find<ClassGroupsController>(),
        confirmDiscard,
        group,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, ClassEditorController controller) {
    final c = controller;
    final t = context.t;
    final theme = Theme.of(context);
    final issue = switch (c.issue) {
      ClassIssue.denied => t('Accès refusé.', 'Access denied.'),
      ClassIssue.invalid => t(
        'Vérifiez le nom et la capacité.',
        'Check the name and capacity.',
      ),
      ClassIssue.failed => t(
        'Enregistrement impossible. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    Widget field(String key, String label, {String? error}) => TextField(
      controller: c.fields[key],
      readOnly: c.saving,
      autofocus: key == 'name',
      keyboardType: key == 'capacity' ? TextInputType.number : null,
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        errorMaxLines: 3,
      ),
      onChanged: (value) => c.change(key, value),
    );
    Widget select<T>(
      String label,
      T? value,
      Map<T?, String> options,
      ValueChanged<T?> onChanged,
    ) => InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          menuMaxHeight: Desk.maxForm,
          onChanged: c.saving ? null : onChanged,
          items: [
            for (final entry in options.entries)
              DropdownMenuItem<T>(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: Focus(
        autofocus: true,
        child: DeskPanel(
          children: [
            Text(
              c.editing
                  ? t('Modifier la classe', 'Edit class')
                  : t('Ajouter une classe', 'Add class'),
              style: theme.textTheme.titleLarge,
            ),
            result(
              context,
              c,
              (staff) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.group,
                children: [
                  field('name', t('Nom de la classe', 'Class name')),
                  field(
                    'shortName',
                    t('Nom court', 'Short name'),
                    error: c.validShortName
                        ? null
                        : t('1 à 32 caractères', '1 to 32 characters'),
                  ),
                  field(
                    'capacity',
                    t('Capacité (facultatif)', 'Capacity (optional)'),
                    error: c.validCapacity
                        ? null
                        : t(
                            'Nombre entier positif requis',
                            'Enter a positive whole number',
                          ),
                  ),
                  select<bool>(
                    t('Suivi des présences', 'Attendance'),
                    c.daily,
                    {
                      false: t('Par séance', 'Per session'),
                      true: t('Par jour', 'Daily'),
                    },
                    c.attendance,
                  ),
                  if (c.teacherAllowed)
                    select<String>(
                      t('Professeur principal', 'Homeroom teacher'),
                      c.teacher,
                      {
                        null: t('Aucun', 'None'),
                        if (c.teacher != null &&
                            !c.teacherNames.containsKey(c.teacher))
                          c.teacher: t('Indisponible', 'Unavailable'),
                        ...c.teacherNames,
                      },
                      c.setTeacher,
                    ),
                  if (c.partial)
                    Text(
                      t(
                        'Classe enregistrée. Vérifiez l’affectation du professeur.',
                        'Class saved. Check the homeroom assignment.',
                      ),
                    ),
                  if (staff.isNotEmpty)
                    select<String>(t('Responsable', 'Coordinator'), c.staffId, {
                      null: t('Aucun', 'None'),
                      if (c.staffId != null && !staff.containsKey(c.staffId))
                        c.staffId: t('Indisponible', 'Unavailable'),
                      ...staff,
                    }, c.coordinator),
                  if (issue != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        issue,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                ],
              ),
            ),
            if (c.saving) const LinearProgressIndicator(),
            DeskGroup([
              TextButton(
                onPressed: c.saving ? null : c.close,
                child: Text(t('Annuler', 'Cancel')),
              ),
              FilledButton(
                onPressed: c.ready ? c.save : null,
                child: Text(t('Enregistrer', 'Save')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Profile extends LView<ClassGroupsController> {
  const _Profile(this.group, {super.key});
  final ClassGroup group;

  @override
  Widget buildView(BuildContext context, ClassGroupsController list) {
    final t = context.t;
    final theme = Theme.of(context);
    return StaffScrollPage(
      child: DeskPage(
        primary: Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: Desk.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DeskGroup([
              IconButton(
                onPressed: list.back,
                tooltip: t('Retour aux classes', 'Back to classes'),
                icon: const Icon(Icons.arrow_back),
              ),
              Semantics(
                header: true,
                child: Text(group.name, style: theme.textTheme.titleLarge),
              ),
            ]),
            if (list.canCreate && list.page.modal == null)
              FilledButton.icon(
                onPressed: list.edit,
                icon: const Icon(Icons.edit_outlined, size: Desk.icon),
                label: Text(t('Modifier la classe', 'Edit class')),
              ),
          ],
        ),
        body: DeskPanel(
          children: [
            DeskGroup([
              ChoiceChip(
                label: Text(t('Profil', 'Profile')),
                selected: !list.assignments,
                onSelected: (_) => list.chooseTab(false),
              ),
              ChoiceChip(
                label: Text(t('Personnel affecté', 'Staff assignments')),
                selected: list.assignments,
                onSelected: (_) => list.chooseTab(true),
              ),
            ]),
            const Divider(height: 1),
            if (list.assignments)
              ClassAssignments(
                group,
                key: ValueKey((
                  list.page.modal,
                  list.uri.queryParameters['modalTarget'],
                )),
              )
            else
              _ProfilePeople(group),
          ],
        ),
      ),
    );
  }
}

class _ProfilePeople extends LScopedView<ClassProfileController> {
  const _ProfilePeople(this.group);
  final ClassGroup group;
  @override
  List<Object?> get args => [group];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => ClassProfileController(scope.find<ClassGroupsController>(), group),
    );
  }

  @override
  Widget buildView(BuildContext context, ClassProfileController controller) {
    final c = controller;
    final t = context.t;
    final theme = Theme.of(context);
    final list = c.list;
    return result(
      context,
      c,
      (people) => SelectionArea(
        child: Wrap(
          spacing: Desk.section,
          runSpacing: Desk.group,
          children: [
            for (final entry in [
              (t('Élèves', 'Students'), list.count(group)?.toString() ?? '—'),
              (t('Capacité', 'Capacity'), group.capacity?.toString() ?? '—'),
              (
                t('Présences', 'Attendance'),
                group.daily
                    ? t('Par jour', 'Daily')
                    : t('Par séance', 'Per session'),
              ),
              (
                t('Professeur principal', 'Homeroom teacher'),
                people.teacher ?? '—',
              ),
              (t('Responsable', 'Coordinator'), people.staff ?? '—'),
            ])
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: Desk.column),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.micro,
                  children: [
                    Text(
                      entry.$1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(entry.$2, style: theme.textTheme.titleMedium),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
