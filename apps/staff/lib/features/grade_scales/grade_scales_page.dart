import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'grade_scale.dart';
import 'grade_scale_editor.dart';
import 'grade_scales_controller.dart';

class GradeScalesPage extends LScopedView<GradeScalesController> {
  const GradeScalesPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => GradeScalesController(scope.find<AppShellController>()));
  }

  @override
  Widget buildView(BuildContext context, GradeScalesController controller) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    final target = c.target;
    final editor = target == null
        ? null
        : GradeScaleEditor(target, key: ValueKey(target));
    if (editor != null && target!.action.metadata) return editor;
    final matches = c.matches;
    final list = SingleChildScrollView(
      key: const PageStorageKey('grade-scales'),
      child: DeskPage(
        reading: true,
        title: t('Barèmes de notation', 'Grading scales'),
        refresh: IconButton(
          tooltip: t('Actualiser', 'Refresh'),
          onPressed: c.refresh,
          icon: const Icon(Icons.refresh),
        ),
        primary: c.manage && c.data != null
            ? FilledButton.icon(
                focusNode: c.addFocus,
                onPressed: c.create,
                icon: const Icon(Icons.add, size: Desk.icon),
                label: Text(t('Ajouter un barème', 'Add scale')),
              )
            : null,
        body: result(
          context,
          c,
          (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: Desk.related,
                spacing: Desk.inset,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Desk.search + Desk.actions,
                    ),
                    child: DeskSearchField(
                      field: c.search,
                      label: t('Nom ou description', 'Name or description'),
                      submit: c.submit,
                      onChanged: c.type,
                    ),
                  ),
                  DeskGroup([
                    if (matches.isNotEmpty)
                      Text(
                        t(
                          '${matches.length} résultat${matches.length > 1 ? "s" : ""}',
                          '${matches.length} result${matches.length == 1 ? "" : "s"}',
                        ),
                      ),
                    TextButton.icon(
                      onPressed: c.export,
                      icon: const Icon(
                        Icons.file_download_outlined,
                        size: Desk.icon,
                      ),
                      label: Text(t('Exporter en CSV', 'Export CSV')),
                    ),
                  ]),
                ],
              ),
              if (c.exported != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    c.exported!
                        ? t('Export lancé.', 'Export started.')
                        : t('Échec de l’export.', 'Export failed.'),
                  ),
                ),
              if (c.invalidTarget)
                DeskEmpty(
                  c.manage
                      ? t(
                          'Cette action est indisponible.',
                          'This action is unavailable.',
                        )
                      : t('Accès refusé', 'Access denied'),
                  action: TextButton(
                    onPressed: c.dismiss,
                    child: Text(t('Fermer', 'Close')),
                  ),
                ),
              if (matches.isEmpty)
                DeskEmpty(
                  c.filtered
                      ? t('Aucun résultat', 'No results')
                      : t('Aucun barème pour le moment', 'No scales yet'),
                  action: c.filtered
                      ? TextButton(
                          onPressed: c.clear,
                          child: Text(
                            t('Effacer la recherche', 'Clear search'),
                          ),
                        )
                      : null,
                ),
              for (final scale in matches)
                _ScaleRow(scale, key: ValueKey(scale.id)),
            ],
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: editor != null,
          child: ExcludeSemantics(excluding: editor != null, child: list),
        ),
        ?editor,
      ],
    );
  }
}

class _ScaleRow extends LView<GradeScalesController> {
  const _ScaleRow(this.scale, {super.key});
  final GradeScale scale;

  @override
  Widget buildView(BuildContext context, GradeScalesController controller) {
    final c = controller;
    final t = context.t;
    final expanded = c.expanded == scale.id;
    final count = scale.intervals.length;
    final bounds = '${scoreText(scale.minimum)} – ${scoreText(scale.maximum)}';
    final sample = c.sample(scale);
    final summary = [
      if (!expanded) bounds,
      if (count == 0)
        t('Incomplet', 'Incomplete')
      else
        t(
          count == 1 ? '1 intervalle' : '$count intervalles',
          count == 1 ? '1 interval' : '$count intervals',
        ),
      if (scale.isDefault) t('Par défaut', 'Default'),
    ].join(' · ');
    Widget actions([GradeInterval? interval]) {
      final canDelete = c.allows(
        interval == null ? ScaleAction.delete : ScaleAction.deleteInterval,
        scale,
        interval,
      );
      final title = interval?.letter ?? scale.name;
      return PopupMenuButton<ScaleAction>(
        tooltip: t('Actions pour $title', 'Actions for $title'),
        onSelected: (action) => c.open(action, scale, interval),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: interval == null
                ? ScaleAction.edit
                : ScaleAction.editInterval,
            child: Text(t('Modifier', 'Edit')),
          ),
          if (canDelete)
            PopupMenuItem(
              value: interval == null
                  ? ScaleAction.delete
                  : ScaleAction.deleteInterval,
              child: Text(
                t('Supprimer', 'Delete'),
                style: TextStyle(color: context.colors.error),
              ),
            ),
        ],
      );
    }

    return DeskPanel(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                expanded: expanded,
                button: true,
                child: InkWell(
                  onTap: () => c.toggle(scale),
                  child: Row(
                    spacing: Desk.related,
                    children: [
                      Icon(expanded ? Icons.expand_less : Icons.expand_more),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: Desk.micro,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                scale.name,
                                style: context.type.titleLarge,
                              ),
                            ),
                            Text(
                              summary,
                              style: context.type.bodySmall?.copyWith(
                                color: context.colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (c.manage) actions(),
          ],
        ),
        if (expanded) ...[
          const Divider(height: 1),
          if (scale.description.isNotEmpty && scale.description != scale.name)
            Text(scale.description),
          if (!scale.continuous)
            Text(
              t(
                'Barème historique · limites inclusives',
                'Legacy scale · inclusive bounds',
              ),
            ),
          if (count == 0)
            Text(
              t(
                'Le premier intervalle commence à ${scoreText(scale.minimum)} et couvre le barème jusqu’à ${scoreText(scale.maximum)}.',
                'The first interval starts at ${scoreText(scale.minimum)} and covers the scale through ${scoreText(scale.maximum)}.',
              ),
            ),
          if (count > 0) ...[
            for (final row in scale.intervals)
              Row(
                spacing: Desk.related,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Desk.micro,
                      children: [
                        Text(row.title, style: context.type.titleMedium),
                        Text(
                          _range(context, row),
                          style: context.type.bodyMedium?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (c.allows(ScaleAction.editInterval, scale, row))
                    actions(row),
                ],
              ),
          ],
          if (c.allows(ScaleAction.addInterval, scale, null))
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => c.open(ScaleAction.addInterval, scale),
                icon: const Icon(Icons.add, size: Desk.icon),
                label: Text(scaleActionTitle(context, ScaleAction.addInterval)),
              ),
            ),
          const Divider(height: 1),
          Wrap(
            spacing: Desk.inset,
            runSpacing: Desk.related,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: Desk.facet,
                child: TextField(
                  controller: sample.field,
                  onChanged: (value) => c.test(scale, value),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: t('Tester une valeur', 'Test a score'),
                  ),
                ),
              ),
              if (sample.entered)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    sample.result ??
                        t('Aucune correspondance', 'No matching interval'),
                    style: context.type.titleMedium,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _range(BuildContext context, GradeInterval row) {
    final min = scoreText(row.minimum);
    final max = scoreText(row.maximum);
    return !scale.continuous || row == scale.intervals.last
        ? context.t('$min à $max inclus', '$min to $max inclusive')
        : context.t('$min à moins de $max', '$min to below $max');
  }
}
