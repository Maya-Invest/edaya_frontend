import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'period_copy.dart';
import 'period_definition.dart';
import 'period_editor_controller.dart';
import 'period_grid_controller.dart';

class PeriodEditor extends LScopedView<PeriodEditorController> {
  const PeriodEditor(this.target, {super.key});
  final GridTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<PeriodEditorController>(
      () => PeriodEditorController(
        scope.find<PeriodGridController>(),
        target,
        scope.find<SettingsController>(),
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, PeriodEditorController controller) {
    final c = controller;
    final t = context.t;
    final issue = c.issue;
    final title = c.wizard
        ? switch (c.step) {
            SetupStep.preset => t('Choisir un modèle', 'Choose a template'),
            SetupStep.tweak => t('Adapter les créneaux', 'Customize slots'),
            SetupStep.preview => t('Vérifier la grille', 'Review the grid'),
          }
        : c.deleting
        ? t('Supprimer le créneau', 'Delete slot')
        : c.period == null
        ? t('Ajouter un créneau', 'Add slot')
        : t('Modifier le créneau', 'Edit slot');
    final step = c.wizard && c.step != SetupStep.preview;
    return CallbackShortcuts(
      bindings: {
        if (!c.busy) const SingleActivator(LogicalKeyboardKey.escape): c.back,
      },
      child: Focus(
        autofocus: c.wizard,
        skipTraversal: true,
        child: StaffScrollPage(
          key: ValueKey(c.step),
          child: DeskPage(
            reading: true,
            title: title,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [
                Text(c.yearName, style: context.type.titleSmall),
                if (c.deleting && c.period != null)
                  Text(
                    '${c.localName(c.period!.label)} · ${rangeLabel(context, c.period!.time)}',
                    style: context.type.bodyLarge,
                  )
                else if (c.wizard)
                  switch (c.step) {
                    SetupStep.preset => _presets(context, c),
                    SetupStep.tweak => _tweak(context, c),
                    SetupStep.preview => _preview(context, c),
                  }
                else if (!c.deleting)
                  _single(context, c),
                if (issue != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      issueLabel(context, issue),
                      style: TextStyle(color: context.colors.error),
                    ),
                  ),
                if (c.busy && c.wizard)
                  LinearProgressIndicator(
                    value: c.grid.done / c.pending.length,
                  ),
                DeskGroup([
                  if (!c.deleting && c.period != null)
                    TextButton.icon(
                      onPressed: c.busy
                          ? null
                          : () => c.grid.open(
                              GridAction.remove,
                              id: c.period!.id,
                            ),
                      style: TextButton.styleFrom(
                        foregroundColor: context.colors.error,
                      ),
                      icon: const Icon(Icons.delete_outline, size: Desk.icon),
                      label: Text(t('Supprimer', 'Delete')),
                    ),
                  if (c.wizard && c.step != SetupStep.preset)
                    OutlinedButton(
                      onPressed: c.busy ? null : c.back,
                      child: Text(t('Retour', 'Back')),
                    ),
                  TextButton(
                    autofocus: c.deleting,
                    onPressed: c.busy ? null : c.grid.close,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    style: c.deleting
                        ? FilledButton.styleFrom(
                            backgroundColor: context.colors.error,
                            foregroundColor: context.colors.onError,
                          )
                        : null,
                    onPressed: c.canSave ? c.submit : null,
                    child: Text(
                      c.busy
                          ? t('Enregistrement…', 'Saving…')
                          : step
                          ? t('Suivant', 'Next')
                          : c.deleting
                          ? t('Supprimer', 'Delete')
                          : c.wizard
                          ? t('Appliquer', 'Apply')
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

  Widget _presets(BuildContext context, PeriodEditorController c) =>
      RadioGroup<Preset>(
        groupValue: c.preset,
        onChanged: (choice) {
          if (choice != null) c.selectPreset(choice);
        },
        child: Column(
          children: [
            for (final preset in Preset.values)
              RadioListTile<Preset>(
                value: preset,
                title: Text(
                  presetName(context, preset),
                  style: context.type.titleSmall,
                ),
                subtitle: Text(presetDescription(context, preset)),
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      );

  Widget _days(
    BuildContext context,
    PeriodEditorController c, {
    bool half = false,
  }) => DeskGroup([
    for (final day in Weekday.values)
      if (!half || c.days.contains(day))
        FilterChip(
          selected: half ? c.half.contains(day) : c.days.contains(day),
          onSelected: c.busy ? null : (_) => c.toggleDay(day, halfDay: half),
          label: Text(weekday(context, day)),
        ),
  ]);

  Widget _tweak(BuildContext context, PeriodEditorController c) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        Text(
          t('Jours de classe', 'School days'),
          style: context.type.titleSmall,
        ),
        _days(context, c),
        if (c.days.isNotEmpty) ...[
          Text(
            t(
              'Demi-journées sans cours dès midi',
              'Half days with no teaching after noon',
            ),
            style: context.type.titleSmall,
          ),
          _days(context, c, half: true),
        ],
        for (final (i, row) in c.rows.indexed) ...[
          const Divider(height: 1),
          _fields(context, c, i, row),
        ],
        OutlinedButton.icon(
          icon: const Icon(Icons.add, size: Desk.icon),
          label: Text(t('Ajouter une ligne', 'Add row')),
          onPressed: c.busy ? null : c.addRow,
        ),
      ],
    );
  }

  Widget _preview(BuildContext context, PeriodEditorController c) {
    final t = context.t;
    final count = c.pending.length;
    final matches = c.conflicts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        Text(
          t('$count créneaux à ajouter', '$count slots to add'),
          style: context.type.titleMedium,
        ),
        if (c.existing > 0)
          Text(
            t(
              'Les ${c.existing} créneaux existants seront conservés.',
              'All ${c.existing} existing slots will be kept.',
            ),
          ),
        if (matches > 0)
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            value: c.accepted,
            title: Text(
              t(
                'Ajouter aussi les $matches créneaux qui chevauchent la grille existante.',
                'Include the $matches slots that overlap existing slots.',
              ),
            ),
            onChanged: c.busy ? null : (value) => c.accept(value == true),
          ),
        for (final day in c.days) ...[
          const Divider(height: 1),
          Text(weekday(context, day), style: context.type.titleSmall),
          for (final slot in c.pending.where((s) => s.time.day == day))
            Text(
              [
                '${clock(slot.time.start)}–${clock(slot.time.end)}',
                displaySlot(context, slot.label),
                if (!slot.rest && !slot.teaching)
                  t('Sans enseignement', 'Non-teaching'),
              ].join(' · '),
            ),
        ],
      ],
    );
  }

  Widget _single(BuildContext context, PeriodEditorController c) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        Text(
          t('Jour de la semaine', 'Weekday'),
          style: context.type.titleSmall,
        ),
        DeskGroup([
          for (final day in Weekday.values)
            ChoiceChip(
              selected: c.day == day,
              onSelected: c.busy ? null : (_) => c.setDay(day),
              label: Text(weekday(context, day)),
            ),
        ]),
        _fields(context, c, 0, c.rows.single),
        TextField(
          controller: c.shortName,
          enabled: !c.busy,
          onChanged: (_) => c.changed(),
          decoration: InputDecoration(labelText: t('Nom court', 'Short name')),
        ),
        if (!c.rows.single.rest)
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            value: c.teaching,
            title: Text(t('Créneau d’enseignement', 'Teaching slot')),
            onChanged: c.busy ? null : (v) => c.setTeaching(v == true),
          ),
      ],
    );
  }

  Widget _fields(
    BuildContext context,
    PeriodEditorController c,
    int i,
    TemplateRow row,
  ) {
    final t = context.t;
    final inputs = c.inputs[i];
    Widget field(
      String label,
      TextEditingController input, {
      String? hint,
      TextInputType? keyboard,
      bool focus = false,
    }) => TextField(
      controller: input,
      keyboardType: keyboard,
      autofocus: focus,
      focusNode: focus ? c.focus : null,
      enabled: !c.busy,
      textInputAction: TextInputAction.next,
      onChanged: (_) => c.changed(),
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
    final name = field(t('Libellé', 'Name'), inputs.label, focus: !c.wizard);
    final values = [
      field(t('Ordre', 'Order'), inputs.order, keyboard: TextInputType.number),
      field(
        t('Début', 'Start'),
        inputs.start,
        hint: 'HH:mm',
        keyboard: TextInputType.datetime,
      ),
      field(
        t('Fin', 'End'),
        inputs.end,
        hint: 'HH:mm',
        keyboard: TextInputType.datetime,
      ),
    ];
    final marking = DeskGroup([
      FilterChip(
        label: Text(t('Pause', 'Break')),
        selected: row.rest,
        onSelected: c.busy ? null : (v) => c.setBreak(i, v),
      ),
      if (c.wizard && c.rows.length > 1)
        IconButton(
          tooltip: t('Supprimer la ligne ${i + 1}', 'Remove row ${i + 1}'),
          onPressed: c.busy ? null : () => c.removeRow(i),
          icon: const Icon(Icons.remove_circle_outline, size: Desk.icon),
        ),
    ]);
    return LayoutBuilder(
      builder: (ctx, box) {
        final big = MediaQuery.textScalerOf(ctx).scale(14) > 16;
        Widget row(List<Widget> children) => Row(
          spacing: Desk.related,
          children: [for (final field in children) Expanded(child: field)],
        );
        if (!big && box.maxWidth >= Desk.railAt) {
          return Row(
            spacing: Desk.inset,
            children: [
              Expanded(flex: 2, child: name),
              Expanded(flex: 3, child: row(values)),
              marking,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.inset,
          children: [name, if (big) ...values else row(values), marking],
        );
      },
    );
  }
}
