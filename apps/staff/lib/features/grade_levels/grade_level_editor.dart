import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'grade_level_editor_controller.dart';
import 'grade_levels_controller.dart';
import 'grade_levels_page.dart' show levelFacts;

class GradeLevelEditor extends LScopedView<GradeLevelEditorController> {
  const GradeLevelEditor(this.target, {super.key});
  final LevelTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => GradeLevelEditorController(
        scope.find<GradeLevelsController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    GradeLevelEditorController controller,
  ) {
    final c = controller;
    final t = context.t;
    final theme = Theme.of(context);
    final title = switch (target.action) {
      LevelAction.create => t('Ajouter un niveau', 'Add grade level'),
      LevelAction.edit => t('Modifier le niveau', 'Edit grade level'),
      LevelAction.delete => t(
        'Supprimer ce niveau ?',
        'Delete this grade level?',
      ),
    };
    final issue = switch (c.issue) {
      LevelIssue.denied => t('Accès refusé.', 'Access denied.'),
      LevelIssue.used => t(
        'Retirez les associations de ce niveau avant de le supprimer.',
        'Remove the links to this grade level before deleting it.',
      ),
      LevelIssue.stale => t(
        'Les données ont changé. Actualisez la page.',
        'The data has changed. Refresh the page.',
      ),
      LevelIssue.invalid => t(
        'Vérifiez les valeurs saisies.',
        'Check the values entered.',
      ),
      LevelIssue.failed => t(
        'Échec de l’enregistrement. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    Widget field(String key, String label, {Widget? suffix}) => TextField(
      controller: c.fields[key],
      autofocus: key == 'name',
      readOnly: c.saving,
      keyboardType: key == 'order' ? TextInputType.number : null,
      decoration: InputDecoration(labelText: label, suffixIcon: suffix),
      onChanged: (value) => c.change(key, value),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: Focus(
        autofocus: true,
        child: StaffScrollPage(
          key: ValueKey(c.confirming),
          child: DeskPage(
            reading: true,
            title: title,
            body: DeskPanel(
              children: [
                result(
                  context,
                  c,
                  (setup) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Desk.group,
                    children: [
                      if (c.partial)
                        Text(
                          t(
                            'Le niveau est enregistré. Le barème reste à appliquer.',
                            'Grade level saved. The scale is still pending.',
                          ),
                        ),
                      if (c.deleting)
                        Text(
                          t(
                            'La suppression de « ${c.level!.name} » est définitive.',
                            'Permanently delete “${c.level!.name}”?',
                          ),
                        )
                      else if (c.confirming) ...[
                        Text(
                          t(
                            'Appliquer le barème « ${c.scale!.name} » à ${c.year} ?',
                            'Apply “${c.scale!.name}” for ${c.year}?',
                          ),
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          t(
                            'Les résultats de ce niveau seront recalculés.',
                            'Results for this grade level will be recalculated.',
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: c.saving ? null : () => c.review(false),
                            child: Text(t('Modifier', 'Edit')),
                          ),
                        ),
                      ] else ...[
                        if (c.editable) ...[
                          field('name', t('Nom du niveau', 'Grade level name')),
                          field('shortName', t('Nom court', 'Short name')),
                          field(
                            'cycle',
                            t('Cycle (facultatif)', 'Cycle (optional)'),
                            suffix: PopupMenuButton<String>(
                              enabled: !c.saving,
                              tooltip: t('Choisir un cycle', 'Choose a cycle'),
                              icon: const Icon(Icons.expand_more),
                              onSelected: c.cycle,
                              itemBuilder: (_) => [
                                for (final choice in [
                                  t('Maternelle', 'Preschool'),
                                  t('Primaire', 'Primary'),
                                  t('Collège', 'Middle school'),
                                  t('Lycée', 'High school'),
                                  t('Supérieur', 'Higher education'),
                                ])
                                  PopupMenuItem(
                                    value: choice,
                                    child: Text(choice),
                                  ),
                              ],
                            ),
                          ),
                          field('order', t('Ordre', 'Order')),
                          if (!c.validDetails && c.detailsChanged)
                            Text(
                              t(
                                'Indiquez un nom, un nom court de 32 caractères maximum et un ordre entier positif.',
                                'Enter a name, a short name of up to 32 characters and a positive whole number for order.',
                              ),
                            ),
                        ] else
                          levelFacts(context, c.level!, withName: true),
                        if (c.grading) ...[
                          const Divider(height: 1),
                          Text(
                            t('Notation · ${c.year}', 'Grading · ${c.year}'),
                            style: theme.textTheme.titleMedium,
                          ),
                          if (!c.chooseScale || setup.scales.isEmpty) ...[
                            if (setup.policy != null)
                              Text(setup.policy!.scale.name),
                            Text(
                              !c.currentYear
                                  ? t(
                                      'Le barème ne peut être modifié que pour l’année publiée en cours.',
                                      'You can only change the scale for the current published year.',
                                    )
                                  : t(
                                      'Aucun barème compatible disponible.',
                                      'No compatible grading scale available.',
                                    ),
                            ),
                          ] else
                            InputDecorator(
                              decoration: InputDecoration(
                                labelText: t('Barème', 'Grading scale'),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<GradeScale>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: c.scale,
                                  menuMaxHeight: Desk.maxForm,
                                  hint: Text(
                                    t('Choisir un barème', 'Choose a scale'),
                                  ),
                                  onChanged: c.saving ? null : c.select,
                                  items: [
                                    if (setup.policy == null)
                                      DropdownMenuItem(
                                        child: Text(
                                          t('Sans barème', 'No scale'),
                                        ),
                                      ),
                                    for (final item in setup.scales)
                                      DropdownMenuItem(
                                        value: item,
                                        child: Text(
                                          '${item.name} · ${scoreText(item.maximum)}',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],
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
                    autofocus: c.deleting,
                    onPressed: c.saving ? null : c.close,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    style: c.deleting
                        ? FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.error,
                            foregroundColor: theme.colorScheme.onError,
                          )
                        : null,
                    onPressed: c.ready ? c.save : null,
                    child: Text(
                      c.deleting
                          ? t('Supprimer', 'Delete')
                          : c.confirming
                          ? t('Confirmer', 'Confirm')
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
