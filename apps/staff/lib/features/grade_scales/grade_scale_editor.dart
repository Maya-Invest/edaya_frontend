import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'grade_scale_editor_controller.dart';
import 'grade_scales_controller.dart';

String scaleActionTitle(BuildContext context, ScaleAction action) =>
    switch (action) {
      ScaleAction.create => context.t('Ajouter un barème', 'Add scale'),
      ScaleAction.edit => context.t('Modifier le barème', 'Edit scale'),
      ScaleAction.delete => context.t(
        'Supprimer ce barème ?',
        'Delete this scale?',
      ),
      ScaleAction.addInterval => context.t(
        'Ajouter un intervalle',
        'Add interval',
      ),
      ScaleAction.editInterval => context.t(
        'Modifier l’intervalle',
        'Edit interval',
      ),
      ScaleAction.deleteInterval => context.t(
        'Supprimer cet intervalle ?',
        'Delete this interval?',
      ),
    };

class GradeScaleEditor extends LScopedView<GradeScaleEditorController> {
  const GradeScaleEditor(this.target, {super.key});
  final ScaleTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => GradeScaleEditorController(
        scope.find<GradeScalesController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    GradeScaleEditorController controller,
  ) {
    final c = controller;
    final t = context.t;
    final title = scaleActionTitle(context, c.action);
    final deleting = c.action.deleting;
    final metadata = c.action.metadata;
    final locked = c.saving;
    final issue = switch (c.issue) {
      ScaleIssue.stale => t(
        'Ce barème a changé. Fermez le formulaire et actualisez la liste.',
        'This scale has changed. Close the form and refresh the list.',
      ),
      ScaleIssue.used when c.action == ScaleAction.delete => t(
        'Ce barème est utilisé. Vous ne pouvez pas le supprimer.',
        'This scale is in use and cannot be deleted.',
      ),
      ScaleIssue.used => t(
        'Un barème par défaut ou déjà utilisé doit garder au moins un intervalle.',
        'Default or assigned scales must keep at least one interval.',
      ),
      ScaleIssue.legacy => t(
        'Convertissez les intervalles existants avant de modifier leurs limites.',
        'Convert legacy intervals before editing thresholds.',
      ),
      ScaleIssue.invalid => t(
        'Vérifiez les limites et les valeurs saisies.',
        'Check the bounds and values entered.',
      ),
      ScaleIssue.denied => t('Accès refusé.', 'Access denied.'),
      ScaleIssue.failed => t(
        'Impossible de confirmer la modification. Réessayez.',
        'Could not confirm this change. Try again.',
      ),
      null => switch (c.invalid) {
        ScaleValidation.metadata => t(
          'Le minimum doit être positif ou nul et les seuils inférieurs au maximum. Utilisez de 0 à 3 décimales compatibles avec ces limites.',
          'Use a minimum of at least zero and a maximum above all thresholds. Choose 0–3 decimal places that fit both bounds.',
        ),
        ScaleValidation.shortName => t(
          'Le nom court est limité à 32 caractères.',
          'Short names are limited to 32 characters.',
        ),
        ScaleValidation.interval => t(
          'Choisissez un code et un minimum uniques. Le minimum doit rester dans le barème, en dessous du maximum.',
          'Choose a distinct code and lower bound within this scale, below its maximum.',
        ),
        _ => null,
      },
    };
    Widget field(
      String key,
      String label, {
      bool number = false,
      bool first = false,
    }) => TextField(
      controller: c.fields[key],
      autofocus: first,
      onChanged: (value) => c.change(key, value),
      readOnly: locked,
      textInputAction: TextInputAction.next,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
    );
    Widget minimum() => c.fixedMinimum
        ? SelectionArea(
            child: Text(
              t(
                'Minimum fixe · ${c.fields["min"]!.text}',
                'Fixed minimum · ${c.fields["min"]!.text}',
              ),
              style: context.type.titleMedium,
            ),
          )
        : field('min', t('Minimum', 'Minimum'), number: true);
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        if (!metadata)
          Semantics(
            header: true,
            child: Text(title, style: context.type.headlineMedium),
          ),
        if (deleting)
          Text(
            c.interval?.title ?? c.scale!.name,
            style: context.type.titleMedium,
          )
        else if (metadata) ...[
          field('name', t('Nom *', 'Name *'), first: true),
          field('shortName', t('Nom court', 'Short name')),
          field('description', 'Description'),
          _Pair(minimum(), field('max', 'Maximum', number: true)),
          _Pair(
            field('precision', t('Décimales', 'Decimal places'), number: true),
            DropdownButtonFormField<bool>(
              initialValue: c.truncate,
              items: [
                DropdownMenuItem(
                  value: false,
                  child: Text(t('Au plus proche', 'Nearest')),
                ),
                DropdownMenuItem(
                  value: true,
                  child: Text(t('Tronquer', 'Truncate')),
                ),
              ],
              decoration: InputDecoration(labelText: t('Arrondi', 'Rounding')),
              isExpanded: true,
              itemHeight: null,
              onChanged: locked ? null : c.round,
            ),
          ),
          if (c.action == ScaleAction.create)
            Text(
              t(
                'Ajoutez ensuite des intervalles pour utiliser le barème.',
                'Add intervals after saving to make this scale available.',
              ),
            ),
        ] else ...[
          field('code', 'Code *', first: true),
          field('label', t('Mention *', 'Label *')),
          minimum(),
          Text(
            t(
              'Le seuil suivant détermine la limite supérieure. Le dernier intervalle inclut le maximum.',
              'The next threshold sets the upper bound. The last interval includes the maximum.',
            ),
            style: context.type.bodySmall,
          ),
        ],
        if (issue != null)
          Semantics(
            liveRegion: true,
            child: Text(
              issue,
              style: context.type.bodyMedium?.copyWith(
                color: context.colors.error,
              ),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: Desk.related,
          runSpacing: Desk.related,
          children: [
            TextButton(
              autofocus: deleting,
              onPressed: locked ? null : c.close,
              child: Text(t('Annuler', 'Cancel')),
            ),
            FilledButton(
              style: deleting
                  ? FilledButton.styleFrom(
                      backgroundColor: context.colors.error,
                      foregroundColor: context.colors.onError,
                    )
                  : null,
              onPressed: c.ready ? c.submit : null,
              child: Text(
                locked
                    ? t('En cours…', 'Working…')
                    : deleting
                    ? t('Supprimer', 'Delete')
                    : t('Enregistrer', 'Save'),
              ),
            ),
          ],
        ),
      ],
    );

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: FocusScope(
        node: c.focus,
        autofocus: true,
        child: metadata
            ? StaffScrollPage(
                child: DeskPage(
                  title: title,
                  reading: true,
                  body: DeskPanel(children: [body]),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  ModalBarrier(
                    color: context.colors.scrim.withValues(alpha: .36),
                    onDismiss: c.close,
                    barrierSemanticsDismissible: false,
                  ),
                  SafeArea(
                    minimum: const EdgeInsets.all(Desk.inset),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: Desk.maxForm,
                        ),
                        child: Material(
                          color: context.colors.surface,
                          elevation: 5,
                          borderRadius: BorderRadius.circular(
                            Desk.dialogRadius,
                          ),
                          child: Semantics(
                            namesRoute: true,
                            scopesRoute: true,
                            explicitChildNodes: true,
                            label: title,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(Desk.section),
                              child: body,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Pair extends LView<GradeScaleEditorController> {
  const _Pair(this.left, this.right);
  final Widget left, right;
  @override
  Widget buildView(
    BuildContext context,
    GradeScaleEditorController controller,
  ) => LayoutBuilder(
    builder: (context, box) =>
        Desk.stackFilters(box.maxWidth, MediaQuery.textScalerOf(context))
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.group,
            children: [left, right],
          )
        : Row(
            spacing: Desk.inset,
            children: [
              Expanded(child: left),
              Expanded(child: right),
            ],
          ),
  );
}
