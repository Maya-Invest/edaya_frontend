import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'grade_level.dart';
import 'grade_level_editor.dart';
import 'grade_level_links.dart';
import 'grade_levels_controller.dart';

/// The selected year is provided by the shell. Records reached by deep link
/// resolve their own level before the shared selector normalizes the URL.
class GradeLevelsPage extends LScopedView<GradeLevelsController> {
  const GradeLevelsPage({
    super.key,
    this.childBuilder,
    this.subjectLevelId,
    this.classLevelId,
  });
  final Widget Function(GradeLevel)? childBuilder;
  final String? subjectLevelId, classLevelId;
  @override
  List<Object?> get args => [subjectLevelId, classLevelId];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => GradeLevelsController(
        scope.find<AppShellController>(),
        recordLevelId: subjectLevelId ?? classLevelId,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, GradeLevelsController controller) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    final target = c.target;

    final level = c.selected;
    return StaffLayers(
      dialog: target == null
          ? null
          : GradeLevelEditor(target, key: ValueKey(target)),
      onCancel: c.dismiss,
      child: SingleChildScrollView(
        key: PageStorageKey(('structure', level?.id)),
        child: DeskPage(
          body: result(context, c, (data) {
            if (c.action != null && target == null) {
              return DeskGroup([
                Text(
                  c.action == LevelAction.delete &&
                          level != null &&
                          c.count(level) > 0
                      ? t(
                          'Des classes utilisent ce niveau.',
                          'This grade level has classes.',
                        )
                      : t('Action indisponible.', 'Action unavailable.'),
                ),
                TextButton(
                  onPressed: c.dismiss,
                  child: Text(t('Retour', 'Back')),
                ),
              ]);
            }
            if (level == null) {
              if (c.classId != null) {
                return DeskGroup([
                  Text(t('Classe introuvable.', 'Class not found.')),
                  TextButton(
                    onPressed: c.returnToClasses,
                    child: Text(t('Retour aux classes', 'Back to classes')),
                  ),
                ]);
              }
              return Column(
                children: [
                  const _LevelActions(),
                  Text(
                    data.levels.isEmpty
                        ? t(
                            'Aucun niveau pour cette école.',
                            'No grade levels in this school.',
                          )
                        : t('Niveau introuvable.', 'Grade level not found.'),
                  ),
                ],
              );
            }
            final content = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                if (c.tabs.length > 1)
                  DeskGroup([
                    for (final tab in c.tabs)
                      TextButton(
                        style: tab == c.tab
                            ? TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.selectionFill,
                              )
                            : null,
                        onPressed: () => c.select(level, tab),
                        child: Semantics(
                          selected: tab == c.tab,
                          child: Text(switch (tab) {
                            StructureTab.details => t('Détails', 'Details'),
                            StructureTab.subjects => t('Matières', 'Subjects'),
                            StructureTab.classes => t('Classes', 'Classes'),
                          }),
                        ),
                      ),
                  ]),
                childBuilder?.call(level) ?? const _Details(),
              ],
            );
            return LayoutBuilder(
              builder: (context, box) {
                if (box.maxWidth < Desk.split ||
                    MediaQuery.textScalerOf(context).scale(14) > 16) {
                  return Column(
                    spacing: Desk.inset,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _LevelActions(),
                      InputDecorator(
                        decoration: InputDecoration(
                          labelText: t('Niveau', 'Grade level'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: Desk.inset,
                            vertical: Desk.micro,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<GradeLevel>(
                            value: level,
                            isExpanded: true,
                            menuMaxHeight: Desk.maxForm,
                            onChanged: c.select,
                            items: [
                              for (final item in data.levels)
                                DropdownMenuItem(
                                  value: item,
                                  child: Text(
                                    item.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      content,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.group,
                  children: [
                    const SizedBox(width: Desk.search, child: _Levels()),
                    Expanded(child: content),
                  ],
                );
              },
            );
          }),
        ),
      ),
    );
  }
}

class _LevelActions extends LView<GradeLevelsController> {
  const _LevelActions({this.search = false});
  final bool search;
  @override
  Widget buildView(BuildContext context, GradeLevelsController c) {
    final t = context.t;
    final add = c.configure && c.data != null && c.modal == null;
    final primary = c.selected == null || c.tab == StructureTab.details;
    final addLabel = t('Ajouter un niveau', 'Add grade level');
    return DeskCollectionToolbar(
      search: search
          ? DeskSearchField(
              field: c.search,
              label: t('Niveau ou cycle', 'Grade level or cycle'),
              submit: c.submit,
              onChanged: c.type,
            )
          : null,
      summary: context.labels.resultCount(c.matches.length),
      primary: add && primary
          ? FilledButton.icon(
              onPressed: () => c.open(LevelAction.create),
              icon: const Icon(Icons.add, size: Desk.icon),
              label: Text(addLabel),
            )
          : null,
      menu: c.modal == null
          ? DeskCollectionMenu(
              label: t('Actions des niveaux', 'Grade level actions'),
              commands: {
                if (add && !primary) addLabel: () => c.open(LevelAction.create),
                if (c.tab == StructureTab.details && c.canEdit)
                  t('Modifier le niveau', 'Edit grade level'): () =>
                      c.open(LevelAction.edit),
                if (c.tab == StructureTab.details && c.canDelete)
                  t('Supprimer', 'Delete'): () => c.open(LevelAction.delete),
                t('Actualiser', 'Refresh'): c.refresh,
              },
            )
          : null,
    );
  }
}

class _Levels extends LView<GradeLevelsController> {
  const _Levels();
  @override
  Widget buildView(BuildContext context, GradeLevelsController controller) {
    final c = controller;
    final t = context.t;
    final visible = c.matches;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        const _LevelActions(search: true),
        if (visible.isEmpty)
          Text(t('Aucun niveau trouvé.', 'No matching grade levels.')),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .6,
          ),
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Desk.panelRadius),
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListView.builder(
              primary: false,
              shrinkWrap: true,
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final level = visible[index];
                final count = c.count(level);
                return ListTile(
                  selected: level == c.selected,
                  selectedTileColor: colors.selectionFill,
                  selectedColor: colors.selectionInk,
                  onTap: () => c.select(level),
                  title: Text(level.name),
                  trailing: Tooltip(
                    message: t('Classes', 'Classes'),
                    child: Text('$count'),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

Widget levelFacts(
  BuildContext context,
  GradeLevel level, {
  bool withName = false,
}) {
  final t = context.t;
  final theme = Theme.of(context);
  return SelectionArea(
    child: Wrap(
      spacing: Desk.section,
      runSpacing: Desk.inset,
      children: [
        for (final fact in [
          if (withName) (t('Niveau', 'Grade level'), level.name),
          if (level.name != level.shortName)
            (t('Nom court', 'Short name'), level.shortName),
          (t('Cycle', 'Cycle'), level.cycle.isEmpty ? '—' : level.cycle),
          (t('Ordre', 'Order'), '${level.order}'),
        ])
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: Desk.target),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.micro,
              children: [
                Text(
                  fact.$1,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(fact.$2, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Details extends LView<GradeLevelsController> {
  const _Details();
  @override
  Widget buildView(BuildContext context, GradeLevelsController controller) {
    final c = controller;
    final t = context.t;
    final theme = Theme.of(context);
    final level = c.selected!;
    final policy = c.policy;
    final count = c.count(level);
    return DeskPanel(
      children: [
        levelFacts(context, level),
        const Divider(height: 1),
        Text(
          t('Barème de notation', 'Grading scale'),
          style: theme.textTheme.titleMedium,
        ),
        if (policy == null)
          Text(
            t(
              'Aucun barème défini pour cette année.',
              'No grading scale for this year.',
            ),
          )
        else
          DeskGroup([
            Text(policy.scale.name),
            Text(
              '${scoreText(policy.scale.minimum)} → ${scoreText(policy.scale.maximum)}',
            ),
            switch (policy.status) {
              'completed' => DeskStatus(
                t('À jour', 'Up to date'),
                tone: DeskTone.success,
              ),
              'updating' => DeskStatus(
                t('Mise à jour en cours', 'Updating'),
                tone: DeskTone.info,
              ),
              'failed' => DeskStatus(
                t('Échec du calcul', 'Calculation failed'),
                tone: DeskTone.danger,
              ),
              _ => DeskStatus(
                t('En attente', 'Pending'),
                tone: DeskTone.neutral,
              ),
            },
            if (policy.status == 'failed' &&
                c.gradeAccess(level.id) &&
                !c.refreshFailed)
              OutlinedButton(
                onPressed: c.retrying
                    ? null
                    : () => c.refreshPolicy(retryFailed: true),
                child: Text(t('Relancer le calcul', 'Retry calculation')),
              ),
          ]),
        if (c.refreshFailed)
          DeskGroup([
            Text(t('Actualisation impossible.', 'Could not refresh.')),
            TextButton(
              onPressed: c.refreshPolicy,
              child: Text(t('Réessayer', 'Retry')),
            ),
          ]),
        if (c.configure && count > 0)
          Text(
            t(
              '$count classe${count == 1 ? "" : "s"} · suppression impossible',
              '$count class${count == 1 ? "" : "es"} · cannot delete',
            ),
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
