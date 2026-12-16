import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'subject_catalog.dart';
import 'subject_catalog_controller.dart';
import 'subject_editor_controller.dart';

String subjectIssue(BuildContext context, SubjectIssue issue) =>
    switch (issue) {
      SubjectIssue.denied => context.t('Accès refusé.', 'Access denied.'),
      SubjectIssue.stale => context.t(
        'Les données ont changé. Revenez à la liste et réessayez.',
        'The data has changed. Return to the list and try again.',
      ),
      SubjectIssue.used => context.t(
        'Des cours ou des évaluations utilisent cette matière.',
        'Lessons or assessments use this subject.',
      ),
      SubjectIssue.invalid => context.t(
        'Vérifiez les valeurs saisies.',
        'Check the values entered.',
      ),
      SubjectIssue.failed => context.t(
        'Enregistrement impossible. Réessayez.',
        'Could not save. Try again.',
      ),
    };
String ungrouped(BuildContext c) =>
    c.t('Matières sans module', 'Ungrouped subjects');

class SubjectEditor extends LScopedView<SubjectEditorController> {
  const SubjectEditor(this.target, {super.key});
  final SubjectTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SubjectEditorController(
        scope.find<SubjectCatalogController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SubjectEditorController controller) {
    final c = controller;
    final t = context.t;
    final title = switch (c.action) {
      SubjectAction.create => t('Ajouter une matière', 'Add subject'),
      SubjectAction.edit => t('Modifier la matière', 'Edit subject'),
      SubjectAction.remove => t('Supprimer la matière', 'Delete subject'),
      SubjectAction.addChapter => t('Ajouter un chapitre', 'Add chapter'),
      SubjectAction.editChapter => t('Modifier le chapitre', 'Edit chapter'),
      SubjectAction.removeChapter => t(
        'Supprimer le chapitre',
        'Delete chapter',
      ),
      SubjectAction.createModule => t('Ajouter un module', 'Add module'),
      SubjectAction.editModule => t('Modifier le module', 'Edit module'),
      SubjectAction.removeModule => t('Supprimer le module', 'Delete module'),
      SubjectAction.members => t('Matières du module', 'Module members'),
      SubjectAction.order => t('Ordre des modules', 'Module order'),
      SubjectAction.settings => t('Paramètres du bulletin', 'Report settings'),
    };
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: Focus(
        autofocus: true,
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Desk.maxReading),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: context.type.titleLarge),
                ),
                result(context, c, (options) => _Form(options)),
                if (c.issue case final problem?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      subjectIssue(context, problem),
                      style: context.type.bodyMedium?.copyWith(
                        color: context.colors.error,
                      ),
                    ),
                  ),
                DeskGroup([
                  TextButton(
                    onPressed: c.busy ? null : c.close,
                    autofocus: c.deleting,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  if (c.data != null)
                    FilledButton(
                      onPressed: c.ready ? c.save : null,
                      style: c.deleting
                          ? FilledButton.styleFrom(
                              backgroundColor: context.colors.error,
                              foregroundColor: context.colors.onError,
                            )
                          : null,
                      child: Text(
                        c.busy
                            ? t('Enregistrement…', 'Saving…')
                            : c.deleting
                            ? t('Supprimer', 'Delete')
                            : t('Enregistrer', 'Save'),
                      ),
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

class _Form extends LView<SubjectEditorController> {
  const _Form(this.options);
  final EditorOptions options;
  @override
  Widget buildView(BuildContext context, SubjectEditorController controller) {
    final c = controller;
    final t = context.t;
    final module = c.module;
    final scale = c.scale;
    Widget field(
      String key,
      String title, {
      String? helper,
      bool numeric = false,
      bool focus = false,
    }) => TextField(
      controller: c.fields[key],
      onChanged: (v) => c.change(key, v),
      autofocus: focus,
      readOnly: c.busy,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(
        labelText: title,
        helperText: helper,
        helperMaxLines: 4,
      ),
    );
    Widget select(String key, String title, Map<String, String> values) =>
        InputDecorator(
          decoration: InputDecoration(
            labelText: title,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: Desk.inset,
              vertical: Desk.micro,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: values.containsKey(c.value(key)) ? c.value(key) : null,
              isExpanded: true,
              menuMaxHeight: Desk.maxForm,
              itemHeight: null,
              onChanged: c.busy
                  ? null
                  : (v) {
                      if (v != null) c.change(key, v);
                    },
              items: [
                for (final item in values.entries)
                  DropdownMenuItem(
                    value: item.key,
                    child: Text(item.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
        );
    Widget pair(Widget a, Widget b) => LayoutBuilder(
      builder: (context, box) =>
          Desk.stackFilters(box.maxWidth, MediaQuery.textScalerOf(context))
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [a, b],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.inset,
              children: [
                Expanded(child: a),
                Expanded(child: b),
              ],
            ),
    );
    Widget reference(bool categories) {
      final kind = categories ? categoriesKind : disciplinesKind;
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: c.busy ? null : () => c.page.reference(kind),
          child: Text(
            categories
                ? t('Configurer les catégories', 'Manage categories')
                : t('Configurer les disciplines', 'Manage disciplines'),
          ),
        ),
      );
    }

    final names = pair(
      field('name', t('Nom', 'Name'), focus: true),
      field(
        'short',
        t('Nom court', 'Short name'),
        helper: c.value('short').characters.length > 32
            ? t('32 caractères au maximum.', 'Up to 32 characters.')
            : null,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        if (c.chapterForm) ...[
          Text(c.subject!.name, style: context.type.titleMedium),
          names,
          TextField(
            controller: c.fields['description'],
            onChanged: (v) => c.change('description', v),
            readOnly: c.busy,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: t('Description', 'Description'),
            ),
          ),
          pair(
            field('order', t('Ordre', 'Order'), numeric: true),
            field(
              'weight',
              t('Poids de progression', 'Progress weight'),
              numeric: true,
            ),
          ),
          field(
            'hours',
            t('Heures estimées', 'Estimated hours'),
            helper: t(
              'Facultatif, supérieur à zéro.',
              'Optional, greater than zero.',
            ),
            numeric: true,
          ),
          if (c.dirty && !c.validChapter)
            Text(
              t(
                'Précisez les deux noms, un ordre et un poids positifs.',
                'Enter both names, a positive order and a positive weight.',
              ),
            ),
        ] else if (c.action == SubjectAction.removeChapter)
          Text(
            t(
              'Supprimer le chapitre « ${c.chapter!.name} » de la progression ?',
              'Delete “${c.chapter!.name}” from this subject?',
            ),
          )
        else if (c.action == SubjectAction.remove)
          Text(
            t(
              'Retirer « ${c.subject!.name} » du niveau et de ses classes ? Les chapitres associés seront supprimés.',
              'Remove “${c.subject!.name}” from this grade and its classes? Its chapters will be deleted.',
            ),
          )
        else if (c.creating || c.editing) ...[
          if (c.catalog.categories.isEmpty) ...[
            Text(
              t(
                'Ajoutez une catégorie avant de créer une matière.',
                'Add a category before creating a subject.',
              ),
            ),
            if (categoriesKind.canRead(c.work)) reference(true),
          ] else ...[
            names,
            if (c.editing && c.catalog.category(c.value('category')) == null)
              Text(
                t(
                  'La catégorie enregistrée est indisponible. Choisissez une catégorie active.',
                  'The saved category is unavailable. Choose an active category.',
                ),
              ),
            pair(
              select('category', t('Catégorie', 'Category'), {
                for (final entry in c.catalog.categories)
                  entry.id: entry.label(categoriesKind, context.labels),
              }),
              select('color', t('Couleur', 'Color'), {
                'mint': t('Menthe', 'Mint'),
                'sky': t('Ciel', 'Sky'),
                'warm': t('Chaud', 'Warm'),
              }),
            ),
            pair(
              select('optional', t('Type de matière', 'Subject type'), {
                'no': t('Obligatoire', 'Required'),
                'yes': t('Optionnelle', 'Optional'),
              }),
              field(
                'coefficient',
                t('Coefficient', 'Coefficient'),
                helper: t(
                  'Facultatif, supérieur à zéro.',
                  'Optional, greater than zero.',
                ),
                numeric: true,
              ),
            ),
            if (c.page.configure)
              select('module', t('Module', 'Module'), {
                '': ungrouped(context),
                for (final m in c.catalog.modules) m.id: m.name,
              }),
            if (options.disciplines.isNotEmpty)
              select(
                'discipline',
                t('Discipline académique', 'Academic discipline'),
                {
                  '': t('Non configurée', 'Not configured'),
                  for (final item in options.disciplines) item.id: item.name,
                },
              ),
            if (disciplinesKind.canManage(c.work)) reference(false),
            if (c.editing) ...[
              Text(
                t(
                  'Volume horaire partagé entre les classes',
                  'Workload shared across classes',
                ),
                style: context.type.titleMedium,
              ),
              field(
                'weekly',
                t('Périodes par semaine', 'Periods per week'),
                numeric: true,
              ),
              pair(
                field(
                  'minimum',
                  t('Durée minimale', 'Minimum period span'),
                  numeric: true,
                ),
                field(
                  'maximum',
                  t('Durée maximale', 'Maximum period span'),
                  numeric: true,
                ),
              ),
              Text(
                c.validWorkload
                    ? t(
                        'En périodes. Laissez vide pour utiliser les valeurs par défaut.',
                        'Measured in periods. Leave blank to use defaults.',
                      )
                    : t(
                        'Utilisez des nombres entiers positifs avec un maximum supérieur ou égal au minimum.',
                        'Use positive whole numbers and a maximum at least as large as the minimum.',
                      ),
              ),
            ],
          ],
        ] else if (c.deleting)
          Text(
            t(
              'Supprimer « ${module!.name} » ? Les matières seront conservées sans module.',
              'Delete “${module.name}”? Its subjects will become ungrouped.',
            ),
          )
        else if (c.action == SubjectAction.members) ...[
          Text(module!.name, style: context.type.titleMedium),
          if (c.catalog.subjects.isEmpty)
            Text(
              t(
                'Aucune matière pour ce niveau.',
                'No subjects for this grade level.',
              ),
            ),
          Column(
            children: [
              for (final s in c.catalog.subjects)
                CheckboxListTile(
                  value: c.selected(s),
                  onChanged: c.busy ? null : (_) => c.member(s),
                  title: Text(t(s.name, s.english)),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  subtitle: s.moduleId != null && s.moduleId != module.id
                      ? Text(c.catalog.module(s.moduleId)!.name)
                      : null,
                ),
            ],
          ),
        ] else if (c.action == SubjectAction.order)
          Column(
            children: [
              for (final (i, item) in c.order.indexed)
                _Rank(item, i, key: ValueKey(item.id)),
            ],
          )
        else if (c.action == SubjectAction.settings) ...[
          if (scale == null)
            Text(
              t(
                'Définissez un barème sur ce niveau pour saisir un seuil.',
                'Set a grade scale on this level to enter a threshold.',
              ),
            ),
          if (scale != null || c.catalog.threshold != null)
            field(
              'threshold',
              t('Seuil de réussite', 'Pass threshold'),
              numeric: true,
              focus: true,
              helper: scale == null
                  ? t(
                      'Effacez pour désactiver le seuil.',
                      'Clear to disable the threshold.',
                    )
                  : t(
                      'De ${scoreText(scale.minimum)} à ${scoreText(scale.maximum)}, ${scale.precision} décimales maximum. Laissez vide pour désactiver.',
                      'Between ${scoreText(scale.minimum)} and ${scoreText(scale.maximum)}, up to ${scale.precision} decimals. Leave blank to disable.',
                    ),
            ),
        ] else ...[
          names,
          pair(
            field('order', t('Ordre', 'Order'), numeric: true),
            select('mode', t('Pondération', 'Weighting'), {
              'subject_coefficients': t(
                'Somme des coefficients',
                'Sum of coefficients',
              ),
              'explicit': t('Poids explicite', 'Explicit weight'),
            }),
          ),
          if (c.explicit)
            field(
              'weight',
              t('Poids', 'Weight'),
              numeric: true,
              helper: t('Supérieur à zéro.', 'Greater than zero.'),
            ),
        ],
      ],
    );
  }
}

class _Rank extends LView<SubjectEditorController> {
  const _Rank(this.item, this.index, {super.key});
  final ReportModule item;
  final int index;
  @override
  Widget buildView(BuildContext context, SubjectEditorController controller) {
    final c = controller;
    final t = context.t;
    final row = Row(
      children: [
        const Icon(Icons.drag_indicator, size: Desk.icon),
        const SizedBox(width: Desk.related),
        Expanded(child: Text(item.name)),
        IconButton(
          tooltip: t('Monter · ${item.name}', 'Move up · ${item.name}'),
          onPressed: index == 0 || c.busy
              ? null
              : () => c.reorder(item, index - 1),
          icon: const Icon(Icons.arrow_upward, size: Desk.icon),
        ),
        IconButton(
          tooltip: t('Descendre · ${item.name}', 'Move down · ${item.name}'),
          onPressed: index == c.order.length - 1 || c.busy
              ? null
              : () => c.reorder(item, index + 1),
          icon: const Icon(Icons.arrow_downward, size: Desk.icon),
        ),
      ],
    );
    return DragTarget<ReportModule>(
      onWillAcceptWithDetails: (e) => e.data != item && !c.busy,
      onAcceptWithDetails: (e) => c.reorder(e.data, index),
      builder: (ctx, candidates, _) => ColoredBox(
        color: candidates.isEmpty
            ? Colors.transparent
            : context.colors.selectionFill,
        child: Draggable<ReportModule>(
          maxSimultaneousDrags: c.busy ? 0 : 1,
          data: item,
          feedback: Material(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(Desk.inset),
              child: Text(item.name),
            ),
          ),
          child: row,
        ),
      ),
    );
  }
}
