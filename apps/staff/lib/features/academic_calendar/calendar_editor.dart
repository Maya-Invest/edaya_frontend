import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'academic_calendar_controller.dart';
import 'academic_catalog.dart';
import 'calendar_copy.dart';
import 'calendar_editor_controller.dart';

class CalendarEditor extends LScopedView<CalendarEditorController> {
  const CalendarEditor(this.target, {super.key});
  final CalendarTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => CalendarEditorController(
        scope.find<AcademicCalendarController>(),
        target,
        scope.find<SettingsController>(),
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, CalendarEditorController controller) {
    final c = controller;
    final t = context.t;
    final action = c.action;
    final title = actionTitle(context, action);
    final name = c.targetName;
    final error = c.error;

    Widget field(
      TextEditingController input,
      String label, {
      bool? first,
      bool focus = false,
    }) {
      return TextField(
        controller: input,
        enabled: !c.busy,
        focusNode: focus ? c.focus : null,
        autofocus: focus,
        keyboardType: first == null
            ? TextInputType.text
            : TextInputType.datetime,
        textInputAction: TextInputAction.next,
        onChanged: (_) => c.change(),
        decoration: InputDecoration(
          labelText: label,
          hintText: first == null
              ? null
              : c.dayFirst
              ? 'JJ/MM/AAAA'
              : 'YYYY-MM-DD',
          suffixIcon: first == null
              ? null
              : IconButton(
                  tooltip: t('Choisir la date', 'Choose date'),
                  icon: const Icon(
                    Icons.calendar_today_outlined,
                    size: Desk.icon,
                  ),
                  onPressed: c.busy
                      ? null
                      : () => c.chooseDate(
                          first,
                          (day) => showLevitDialog<DateTime>(
                            context: context,
                            builder: (_) => DatePickerDialog(
                              initialDate: day ?? DateTime.now(),
                              firstDate: DateTime(1),
                              lastDate: DateTime(9999, 12, 31),
                            ),
                          ),
                        ),
                ),
        ),
      );
    }

    final dates = [
      field(
        c.start,
        t('Date de début', 'Start date'),
        first: true,
        focus: action == CalendarAction.create,
      ),
      field(c.end, t('Date de fin', 'End date'), first: false),
    ];
    return CallbackShortcuts(
      bindings: {
        if (!c.busy)
          const SingleActivator(LogicalKeyboardKey.escape): c.parent.close,
      },
      child: StaffScrollPage(
        child: DeskPage(
          reading: true,
          title: title,
          body: Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Desk.maxForm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.group,
                children: [
                  if (!action.form && name != null)
                    Text(
                      _description(context, action, name),
                      style: context.type.bodyLarge,
                    ),
                  if (action.form) ...[
                    if (action == CalendarAction.createPeriod)
                      Text(name!, style: context.type.titleMedium),
                    if (action == CalendarAction.create)
                      Text(
                        t(
                          'Les périodes seront créées en brouillon avec l’année.',
                          'Periods will be created as drafts with the year.',
                        ),
                      ),
                    LayoutBuilder(
                      builder: (context, box) =>
                          Desk.stackFilters(
                            box.maxWidth,
                            MediaQuery.textScalerOf(context),
                          )
                          ? Column(spacing: Desk.group, children: dates)
                          : Row(
                              spacing: Desk.inset,
                              children: [
                                for (final date in dates) Expanded(child: date),
                              ],
                            ),
                    ),
                    field(
                      c.name,
                      t('Libellé', 'Name'),
                      focus: action != CalendarAction.create,
                    ),
                    field(c.shortName, t('Nom court', 'Short name')),
                    if (c.period) ...[
                      Text(
                        t('Type de période', 'Period type'),
                        style: context.type.titleSmall,
                      ),
                      DeskGroup([
                        for (final type in [
                          if (c.unspecified) null,
                          'trimester',
                          'semester',
                          'other',
                        ])
                          ChoiceChip(
                            label: Text(switch (type) {
                              'trimester' => t('Trimestre', 'Trimester'),
                              'semester' => t('Semestre', 'Semester'),
                              'other' => t('Autre', 'Other'),
                              _ => t('Non précisé', 'Unspecified'),
                            }),
                            selected: c.fields.type == type,
                            onSelected: c.busy
                                ? null
                                : (_) => c.change(type: type, changeType: true),
                          ),
                      ]),
                    ],
                  ],
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        issueText(context, error),
                        style: TextStyle(color: context.colors.error),
                      ),
                    ),
                  DeskGroup([
                    TextButton(
                      autofocus: !action.form,
                      focusNode: action.form ? null : c.focus,
                      onPressed: c.busy ? null : c.parent.close,
                      child: Text(t('Annuler', 'Cancel')),
                    ),
                    FilledButton(
                      style: action.destructive
                          ? FilledButton.styleFrom(
                              backgroundColor: context.colors.error,
                              foregroundColor: context.colors.onError,
                            )
                          : null,
                      onPressed: c.canSubmit ? c.submit : null,
                      child: Text(
                        c.busy
                            ? t('Enregistrement…', 'Saving…')
                            : action.form
                            ? t('Enregistrer', 'Save')
                            : title,
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _description(
    BuildContext context,
    CalendarAction action,
    String name,
  ) => switch (action) {
    CalendarAction.archiveYear => context.t(
      '« $name » ne pourra plus être modifiée.',
      '“$name” will become read-only.',
    ),
    CalendarAction.deleteYear || CalendarAction.deletePeriod => context.t(
      'Supprimer définitivement « $name » ?',
      'Permanently delete “$name”?',
    ),
    _ => context.t(
      'Confirmer la publication de « $name » ?',
      'Publish “$name”?',
    ),
  };
}
