import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/grade_levels/grade_level.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_controller.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_page.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'subject_catalog.dart';
import 'subject_catalog_controller.dart';
import 'subject_editor.dart';
import 'subject_link_controller.dart';
import 'subject_progression.dart';
import 'subject_compatibility.dart';

class SubjectCatalogPage extends LView<AppShellController> {
  const SubjectCatalogPage(this.work, {super.key});
  final Workspace work;
  @override
  Widget buildView(BuildContext context, AppShellController controller) {
    final location = controller.router.address;
    if (SubjectLevelController.handles(location)) {
      return SubjectLevelLink(location, key: ValueKey((work, location)));
    }
    final id = SubjectLinkController.subjectId(controller.router.address);
    if (id != null) return _SubjectLink(id, key: ValueKey((work, id)));
    return GradeLevelsPage(
      childBuilder: (level) => _Catalog(level, key: ValueKey((work, level.id))),
    );
  }
}

class _SubjectLink extends LScopedView<SubjectLinkController> {
  const _SubjectLink(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SubjectLinkController(scope.find<AppShellController>(), id),
    );
  }

  @override
  Widget buildView(BuildContext context, SubjectLinkController controller) {
    final c = controller;
    final t = context.t;
    if (c.redirecting) return const Center(child: CircularProgressIndicator());
    if (c.data case final grade?) {
      return GradeLevelsPage(
        subjectLevelId: grade,
        childBuilder: (level) => _Catalog(level, key: ValueKey((id, level.id))),
      );
    }
    return SingleChildScrollView(
      child: DeskPage(
        title: t('Matières', 'Subjects'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton(
              onPressed: c.back,
              child: Text(t('Retour aux matières', 'Back to subjects')),
            ),
            if (!c.canLoad)
              Text(t('Accès refusé.', 'Access denied.'))
            else
              result(context, c, (_) => const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}

class _Catalog extends LScopedView<SubjectCatalogController> {
  const _Catalog(this.level, {super.key});
  final GradeLevel level;
  @override
  List<Object?> get args => [level];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () =>
          SubjectCatalogController(scope.find<GradeLevelsController>(), level),
    );
  }

  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) {
    final c = controller;
    final t = context.t;
    if (c.work.yearId == null) {
      return Text(t('Aucune année scolaire.', 'No school year.'));
    }
    if (!c.canLoad) return Text(t('Accès refusé.', 'Access denied.'));
    return result(context, c, (catalog) {
      if (c.target case final target?) {
        return SubjectEditor(target, key: ValueKey(target));
      }
      if (c.request != null) {
        return DeskGroup([
          Text(t('Action indisponible.', 'Action unavailable.')),
          TextButton(onPressed: c.close, child: Text(t('Retour', 'Back'))),
        ]);
      }
      if (c.detail) return const SubjectProgression();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.group,
        children: [
          _Toolbar(catalog),
          if (c.issue case final issue?)
            Semantics(
              liveRegion: true,
              child: Text(
                subjectIssue(context, issue),
                style: context.type.bodyMedium?.copyWith(
                  color: context.colors.error,
                ),
              ),
            ),
          if (c.busy) const LinearProgressIndicator(),
          if (c.groups.isEmpty)
            DeskGroup([
              Text(t('Aucune matière trouvée.', 'No matching subjects.')),
              TextButton(
                onPressed: c.clear,
                child: Text(t('Effacer les filtres', 'Clear filters')),
              ),
            ]),
          for (final group in c.groups) _Group(group),
        ],
      );
    });
  }
}

class _Toolbar extends LView<SubjectCatalogController> {
  const _Toolbar(this.data);
  final SubjectCatalog data;
  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) {
    final c = controller;
    final t = context.t;
    final count = c.count;
    final selected = c.categories.where((e) => e.id == c.filter).firstOrNull;
    return Column(
      spacing: Desk.related,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskGroup([
          Text(
            count == 1
                ? t('1 matière', '1 subject')
                : t('$count matières', '$count subjects'),
            style: context.type.titleMedium,
          ),
          if (c.manage)
            FilledButton.icon(
              focusNode: c.addFocus,
              onPressed: c.busy ? null : () => c.open(SubjectAction.create),
              icon: const Icon(Icons.add, size: Desk.icon),
              label: Text(t('Ajouter une matière', 'Add subject')),
            ),
          if (c.configure) ...[
            OutlinedButton(
              focusNode: c.moduleFocus,
              onPressed: c.busy
                  ? null
                  : () => c.open(SubjectAction.createModule),
              child: Text(t('Ajouter un module', 'Add module')),
            ),
            MenuAnchor(
              menuChildren: [
                if (data.modules.length > 1)
                  MenuItemButton(
                    onPressed: () => c.open(SubjectAction.order),
                    child: Text(t('Ordre des modules', 'Module order')),
                  ),
                MenuItemButton(
                  onPressed: () => c.open(SubjectAction.settings),
                  child: Text(t('Paramètres du bulletin', 'Report settings')),
                ),
              ],
              builder: (_, menu, _) => TextButton.icon(
                onPressed: c.busy ? null : menu.open,
                icon: const Icon(Icons.settings_outlined, size: Desk.icon),
                label: Text(t('Bulletin', 'Report card')),
              ),
            ),
          ],
        ]),
        DeskGroup([
          SizedBox(
            width: Desk.search,
            child: DeskSearchField(
              field: c.search,
              label: t('Rechercher une matière', 'Search subjects'),
              submit: c.submit,
              onChanged: c.change,
            ),
          ),
          if (c.categories.isNotEmpty)
            MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  onPressed: () => c.category(null),
                  child: Text(t('Toutes les catégories', 'All categories')),
                ),
                for (final entry in c.categories)
                  MenuItemButton(
                    onPressed: () => c.category(entry.id),
                    child: Text(entry.label(categoriesKind, context.labels)),
                  ),
              ],
              builder: (_, menu, _) => OutlinedButton.icon(
                onPressed: c.busy ? null : menu.open,
                icon: const Icon(Icons.filter_list, size: Desk.icon),
                label: Text(
                  selected?.label(categoriesKind, context.labels) ??
                      t('Catégorie', 'Category'),
                ),
              ),
            ),
        ]),
      ],
    );
  }
}

class _Group extends LView<SubjectCatalogController> {
  const _Group(this.group);
  final ModuleGroup group;
  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) {
    final c = controller;
    final t = context.t;
    final module = group.module;
    final total = group.total;
    final summary = module?.weight != null
        ? t(
            'Poids · ${scoreText(module!.weight!)}',
            'Weight · ${scoreText(module.weight!)}',
          )
        : total == null
        ? t('Coefficients incomplets', 'Missing coefficients')
        : t(
            'Somme des coefficients · ${scoreText(total)}',
            'Total coefficients · ${scoreText(total)}',
          );
    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  module?.name ?? ungrouped(context),
                  style: context.type.titleMedium,
                ),
              ),
              if (module != null)
                Text(
                  summary,
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        if (module != null && c.configure)
          MenuAnchor(
            menuChildren: [
              for (final item in {
                SubjectAction.editModule: t(
                  'Modifier le module',
                  'Edit module',
                ),
                SubjectAction.members: t(
                  'Matières du module',
                  'Module members',
                ),
                if (c.manage)
                  SubjectAction.create: t('Ajouter une matière', 'Add subject'),
                SubjectAction.removeModule: t(
                  'Supprimer le module',
                  'Delete module',
                ),
              }.entries)
                MenuItemButton(
                  onPressed: () => c.open(item.key, module.id),
                  child: Text(item.value),
                ),
            ],
            builder: (_, menu, _) => IconButton(
              onPressed: c.busy ? null : menu.open,
              tooltip: t('Module · ${module.name}', 'Module · ${module.name}'),
              icon: const Icon(Icons.more_horiz),
            ),
          ),
      ],
    );
    final section = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: Desk.related),
        const Divider(height: 1),
        for (final (index, item) in group.visible.indexed) ...[
          _SubjectRow(item, index, group, key: ValueKey(item.id)),
          const Divider(height: 1),
        ],
        if (group.visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Desk.inset),
            child: Text(
              module == null
                  ? t('Aucune matière sans module.', 'No ungrouped subjects.')
                  : t('Ce module est vide.', 'This module is empty.'),
            ),
          ),
      ],
    );
    return c.canMove ? _Drop(destination: module?.id, child: section) : section;
  }
}

class _SubjectRow extends LView<SubjectCatalogController> {
  const _SubjectRow(this.item, this.index, this.group, {super.key});
  final CatalogSubject item;
  final int index;
  final ModuleGroup group;
  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) {
    final c = controller;
    final t = context.t;
    final title = t(item.name, item.english);
    final category = c.data!.label(item)?.label(categoriesKind, context.labels);
    final coefficient = item.coefficient == null
        ? t('Coefficient non défini', 'No coefficient')
        : t(
            'Coef. ${scoreText(item.coefficient!)}',
            'Coeff. ${scoreText(item.coefficient!)}',
          );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.micro,
      children: [
        Text(title, style: context.type.titleSmall),
        Text(
          [
            ?category,
            item.optional
                ? t('Optionnelle', 'Optional')
                : t('Obligatoire', 'Required'),
            coefficient,
          ].join('  ·  '),
          style: context.type.bodySmall,
        ),
        if (item.summary.isNotEmpty)
          Text(
            item.summary,
            style: context.type.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
      ],
    );
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: Desk.inset),
      child: Row(
        children: [
          SizedBox(
            width: Desk.micro,
            height: Desk.actionFace,
            child: ColoredBox(
              color: switch (item.color) {
                'sky' => context.colors.primary,
                'warm' => context.colors.tone(DeskTone.warning).ink,
                _ => context.colors.tone(DeskTone.success).ink,
              },
            ),
          ),
          const SizedBox(width: Desk.related),
          Expanded(child: text),
          if (c.inspect) const Icon(Icons.chevron_right, size: Desk.icon),
        ],
      ),
    );
    final row = Row(
      children: [
        if (c.canMove)
          Draggable<CatalogSubject>(
            data: item,
            feedback: Material(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(Desk.inset),
                child: Text(title),
              ),
            ),
            child: Tooltip(
              message: t('Faire glisser · $title', 'Drag · $title'),
              child: const SizedBox(
                width: Desk.actionFace,
                height: Desk.target,
                child: Icon(Icons.drag_indicator, size: Desk.icon),
              ),
            ),
          ),
        Expanded(
          child: c.inspect
              ? InkWell(onTap: c.busy ? null : () => c.view(item), child: body)
              : body,
        ),
        if (c.manage || c.canMove)
          MenuAnchor(
            menuChildren: [
              if (c.manage)
                MenuItemButton(
                  onPressed: () => c.view(item, edit: true),
                  child: Text(t('Modifier la matière', 'Edit subject')),
                ),
              if (c.canMove) ...[
                if (index > 0)
                  MenuItemButton(
                    onPressed: () => c.step(item, -1),
                    child: Text(t('Monter', 'Move up')),
                  ),
                if (index < group.members.length - 1)
                  MenuItemButton(
                    onPressed: () => c.step(item, 1),
                    child: Text(t('Descendre', 'Move down')),
                  ),
                for (final m in c.data!.modules)
                  if (m.id != item.moduleId)
                    MenuItemButton(
                      onPressed: () => c.move(item.id, m.id),
                      child: Text(
                        t('Déplacer vers ${m.name}', 'Move to ${m.name}'),
                      ),
                    ),
                if (item.moduleId != null)
                  MenuItemButton(
                    onPressed: () => c.move(item.id, null),
                    child: Text(t('Retirer du module', 'Remove from module')),
                  ),
              ],
            ],
            builder: (_, menu, _) => IconButton(
              tooltip: t('Matière · $title', 'Subject · $title'),
              onPressed: c.busy ? null : menu.open,
              icon: const Icon(Icons.more_horiz),
            ),
          ),
      ],
    );
    return c.canMove
        ? _Drop(destination: item.moduleId, before: item.id, child: row)
        : row;
  }
}

class _Drop extends LView<SubjectCatalogController> {
  const _Drop({required this.destination, required this.child, this.before});
  final String? destination, before;
  final Widget child;
  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) =>
      DragTarget<CatalogSubject>(
        onWillAcceptWithDetails: (e) =>
            e.data.id != before && controller.canMove,
        onAcceptWithDetails: (e) =>
            controller.move(e.data.id, destination, before: before),
        builder: (_, items, _) => DecoratedBox(
          decoration: BoxDecoration(
            border: items.isEmpty
                ? null
                : Border(
                    top: BorderSide(color: context.colors.primary, width: 2),
                  ),
          ),
          child: child,
        ),
      );
}
