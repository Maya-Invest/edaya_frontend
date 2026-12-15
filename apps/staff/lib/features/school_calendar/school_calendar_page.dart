import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'school_calendar_controller.dart';
import 'calendar_editor_controller.dart';

extension _Labels on StaffLabels {
  String kind(String key) => switch (key) {
    'holiday' => t('Jour férié', 'Holiday'),
    'vacation' => t('Vacances', 'Break'),
    'closure' => t('Fermeture', 'Closure'),
    'ceremony' => t('Cérémonie', 'Ceremony'),
    _ => t('Tous', 'All'),
  };
}

class SchoolCalendarPage extends LScopedView<SchoolCalendarController> {
  const SchoolCalendarPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<SchoolCalendarController>(
        () => SchoolCalendarController(scope.find<AppShellController>()),
      );
  @override
  Widget buildView(BuildContext context, SchoolCalendarController controller) {
    final c = controller, t = context.t;
    final title = switch (c.action) {
      'create' => t('Ajouter un événement', 'Add event'),
      'edit' => t('Modifier l’événement', 'Edit event'),
      'delete' => t('Supprimer l’événement ?', 'Delete event?'),
      _ => t('Calendrier scolaire', 'School calendar'),
    };
    return SingleChildScrollView(
      key: ValueKey((c.action, c.target?.id)),
      child: DeskPage(
        title: title,
        primary: c.action != null || c.work.yearId == null
            ? null
            : DeskGroup([
                if (c.manage)
                  FilledButton.icon(
                    onPressed: () => c.open('create'),
                    icon: const Icon(Icons.add, size: Desk.icon),
                    label: Text(t('Nouvel événement', 'New event')),
                  ),
                IconButton(
                  tooltip: t(
                    'Exporter les résultats CSV',
                    'Export results as CSV',
                  ),
                  onPressed: c.filtered.isEmpty
                      ? null
                      : () => c.export(t('Toute l’école', 'Whole school')),
                  icon: const Icon(Icons.file_download_outlined),
                ),
              ]),
        body: result(context, c, (data) {
          if (c.work.yearId == null) {
            return DeskEmpty(
              t('Sélectionnez une année scolaire.', 'Select a school year.'),
            );
          }
          if (c.action == 'delete') {
            return DeskPanel(
              children: [
                _Event(c.target!, review: true),
                if (c.failed)
                  Text(
                    t(
                      'Suppression impossible. Réessayez.',
                      'Could not delete. Try again.',
                    ),
                  ),
                DeskGroup([
                  TextButton(
                    onPressed: c.busy ? null : c.close,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: context.colors.error,
                      foregroundColor: context.colors.onError,
                    ),
                    onPressed: c.busy ? null : c.remove,
                    child: Text(t('Supprimer', 'Delete')),
                  ),
                ]),
              ],
            );
          }
          if (c.action != null) return const _Editor();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskGroup([
                SizedBox(
                  width: 300,
                  child: TextField(
                    controller: c.search,
                    onChanged: c.typeSearch,
                    onSubmitted: c.searchNow,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      labelText: t('Titre ou notes', 'Title or notes'),
                    ),
                  ),
                ),
                for (final type in ['all', ...calendarKinds.keys])
                  ChoiceChip(
                    selected: c.type == type,
                    label: Text(context.labels.kind(type)),
                    onSelected: (_) => c.filter(type),
                  ),
              ]),
              if (c.filtered.isEmpty)
                DeskEmpty(
                  t('Aucun événement correspondant', 'No matching events'),
                ),
              for (final e in c.months(context.labels.language).entries) ...[
                Text(e.key, style: context.type.titleMedium),
                for (final row in e.value) ...[
                  const Divider(height: 1),
                  _Event(row),
                ],
              ],
            ],
          );
        }),
      ),
    );
  }
}

class _Event extends LView<SchoolCalendarController> {
  const _Event(this.row, {this.review = false});
  final SchoolEventGroup row;
  final bool review;
  @override
  Widget buildView(BuildContext context, SchoolCalendarController controller) {
    final t = context.t;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.related,
            children: [
              Text(row.title, style: context.type.titleSmall),
              Text(
                [
                  row.range(context.labels.language),
                  if (row.hours.isNotEmpty) row.hours,
                  ?row.primary['location'],
                ].join(' · '),
              ),
              Text(
                [
                  context.labels.kind(row.type),
                  row.scope(
                    controller.classes,
                    t('Toute l’école', 'Whole school'),
                  ),
                  if (row.blocks) t('Sans cours', 'No classes'),
                ].join(' · '),
                style: context.type.bodySmall,
              ),
              if (row.description.isNotEmpty) Text(row.description),
            ],
          ),
        ),
        if (!review && controller.manage)
          PopupMenuButton<String>(
            tooltip: t('Actions pour ${row.title}', 'Actions for ${row.title}'),
            onSelected: (value) => controller.open(value, row),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(t('Modifier', 'Edit'))),
              PopupMenuItem(
                value: 'delete',
                child: Text(t('Supprimer', 'Delete')),
              ),
            ],
          ),
      ],
    );
  }
}

class _Editor extends LScopedView<CalendarEditorController> {
  const _Editor();
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<CalendarEditorController>(
        () => CalendarEditorController(scope.find<SchoolCalendarController>()),
      );
  @override
  Widget buildView(BuildContext context, CalendarEditorController controller) {
    final c = controller, t = context.t;
    Widget input(
      TextEditingController field,
      String label, {
      String? hint,
      int? max,
      int lines = 1,
    }) => TextField(
      controller: field,
      enabled: !c.busy,
      maxLength: max,
      maxLines: lines,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
    Widget pair(Widget a, Widget b) => LayoutBuilder(
      builder: (_, box) => box.maxWidth < 450
          ? Column(spacing: Desk.inset, children: [a, b])
          : Row(
              spacing: Desk.inset,
              children: [
                Expanded(child: a),
                Expanded(child: b),
              ],
            ),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: Focus(
        autofocus: true,
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 710),
            child: DeskPanel(
              children: [
                input(c.title, t('Titre', 'Title')),
                DeskGroup([
                  for (final type in calendarKinds.keys)
                    ChoiceChip(
                      selected: type == c.kind,
                      label: Text(context.labels.kind(type)),
                      onSelected: c.busy ? null : (_) => c.choose(type),
                    ),
                ]),
                pair(
                  input(c.start, t('Début', 'Start date')),
                  input(c.end, t('Fin', 'End date')),
                ),
                pair(
                  input(
                    c.startTime,
                    t('Heure de début', 'Start time'),
                    hint: 'HH:MM',
                  ),
                  input(
                    c.endTime,
                    t('Heure de fin', 'End time'),
                    hint: 'HH:MM',
                  ),
                ),
                input(c.location, t('Lieu', 'Location'), max: 200),
                if (c.kind != 'ceremony')
                  CheckboxListTile(
                    value: c.blocks,
                    onChanged: c.busy ? null : c.block,
                    title: Text(t('Jour sans cours', 'No classes')),
                    subtitle: Text(
                      t(
                        'Bloque la génération de l’emploi du temps.',
                        'Blocks timetable generation.',
                      ),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                if (c.grade)
                  Text(c.initial!.scope(c.classes, ''))
                else ...[
                  CheckboxListTile(
                    value: c.scoped,
                    onChanged: c.busy ? null : c.limit,
                    title: Text(
                      t(
                        'Limiter à certaines classes',
                        'Limit to selected classes',
                      ),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (c.scoped)
                    DeskGroup([
                      for (final entry in c.classes.entries)
                        FilterChip(
                          selected: c.selected.contains(entry.key),
                          label: Text(entry.value),
                          onSelected: c.busy
                              ? null
                              : (_) => c.toggle(entry.key),
                        ),
                    ]),
                ],
                input(c.description, 'Notes', lines: 3),
                if (c.error != null)
                  Text(switch (c.error) {
                    'title' => t('Saisissez un titre.', 'Enter a title.'),
                    'date' => t(
                      'Vérifiez les dates dans l’année scolaire.',
                      'Check that the dates are in order and inside the school year.',
                    ),
                    'time' => t(
                      'Vérifiez les heures de début et de fin.',
                      'Check the start and end times.',
                    ),
                    'scope' => t(
                      'Sélectionnez au moins une classe.',
                      'Select at least one class.',
                    ),
                    _ => t(
                      'Enregistrement incomplet. Réessayez.',
                      'Save incomplete. Try again.',
                    ),
                  }, style: TextStyle(color: context.colors.error)),
                if (c.busy) const LinearProgressIndicator(),
                DeskGroup([
                  TextButton(
                    onPressed: c.busy ? null : c.cancel,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    onPressed: c.busy
                        ? null
                        : () => c.save(context.labels.language),
                    child: Text(t('Enregistrer', 'Save')),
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
