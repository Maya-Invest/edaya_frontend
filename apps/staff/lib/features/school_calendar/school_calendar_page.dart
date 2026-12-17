import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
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
      child: DeskPage(
        body: result(context, c, (data) {
          if (c.work.yearId == null) {
            return DeskEmpty(
              t('Sélectionnez une année scolaire.', 'Select a school year.'),
            );
          }
          Widget? editor;
          if (c.action == 'delete') {
            editor = DeskPanel(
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
          } else if (c.action != null) {
            editor = const _Editor();
          }
          final count = c.filtered.length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.section,
            children: [
              if (editor != null)
                StaffDialog(
                  onDismiss: c.close,
                  child: StaffScrollPage(
                    child: DeskPage(title: title, body: editor),
                  ),
                ),
              DeskCollectionToolbar(
                search: DeskSearchField(
                  field: c.search,
                  label: t('Titre ou notes', 'Title or notes'),
                  onChanged: c.typeSearch,
                  submit: c.searchNow,
                ),
                resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                reset: c.type == 'all' ? null : () => c.filter('all'),
                filter: DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.type == 'all' ? 0 : 1,
                  children: [
                    for (final type in ['all', ...calendarKinds.keys])
                      MenuItemButton(
                        onPressed: () => c.filter(type),
                        leadingIcon: Icon(c.type == type ? Icons.check : null),
                        child: Text(context.labels.kind(type)),
                      ),
                  ],
                ),
                summary: count == 1
                    ? t('1 événement', '1 event')
                    : t('$count événements', '$count events'),
                primary: c.manage
                    ? FilledButton.icon(
                        onPressed: () => c.open('create'),
                        icon: const Icon(Icons.add),
                        label: Text(t('Nouvel événement', 'New event')),
                      )
                    : null,
                menu: DeskCollectionMenu(
                  label: t('Actions du tableau', 'Table actions'),
                  commands: {
                    t(
                      'Exporter les résultats CSV',
                      'Export results as CSV',
                    ): count == 0
                        ? null
                        : () => c.export(t('Toute l’école', 'Whole school')),
                  },
                ),
              ),
              if (count == 0)
                DeskEmpty(
                  t('Aucun événement correspondant', 'No matching events'),
                  icon: Icons.calendar_month_outlined,
                ),
              for (final month in c.months(context.labels.language).entries)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.inset,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        const Divider(),
                        Container(
                          color: context.colors.surface,
                          padding: const EdgeInsets.symmetric(
                            horizontal: Desk.inset,
                          ),
                          child: Semantics(
                            header: true,
                            child: Text(
                              month.key,
                              textAlign: TextAlign.center,
                              style: context.type.titleLarge?.copyWith(
                                fontSize: context.type.titleMedium?.fontSize,
                                color: context.colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    for (final row in month.value)
                      DecoratedBox(
                        key: ValueKey(row.id),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Desk.panelRadius),
                          boxShadow: [
                            BoxShadow(
                              color: context.colors.shadow.withValues(
                                alpha: .04,
                              ),
                              blurRadius: Desk.related,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: DeskPanel(children: [_Event(row)]),
                      ),
                  ],
                ),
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
    final span = row.date != row.end;
    final location = (row.primary['location'] as String?)?.trim() ?? '';
    final scope = row.scope(
      controller.classes,
      t('Toute l’école', 'Whole school'),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.micro,
      children: [
        DeskGroup([
          _kind(context),
          Text(
            [scope, if (row.blocks) t('Sans cours', 'No classes')].join(' · '),
            style: context.type.bodySmall,
          ),
        ]),
        Text(
          row.title,
          style: context.type.titleLarge?.copyWith(
            fontSize: context.type.titleMedium?.fontSize,
          ),
        ),
        if (row.hours.isNotEmpty || location.isNotEmpty)
          DeskGroup([
            if (row.hours.isNotEmpty) _fact(context, Icons.schedule, row.hours),
            if (location.isNotEmpty)
              _fact(context, Icons.place_outlined, location),
          ]),
        if (row.description.isNotEmpty)
          Text(row.description, style: context.type.bodySmall),
      ],
    );
    final menu = review || !controller.manage
        ? null
        : PopupMenuButton<String>(
            tooltip: t('Actions pour ${row.title}', 'Actions for ${row.title}'),
            icon: const Icon(Icons.more_horiz),
            onSelected: (value) => controller.open(value, row),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(t('Modifier', 'Edit'))),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  t('Supprimer', 'Delete'),
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            ],
          );
    final start = _date(context, row.date, span ? t('Début', 'Start') : null);
    final end = span ? _date(context, row.end, t('Fin', 'End')) : null;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < Desk.phone ||
            MediaQuery.textScalerOf(context).scale(14) > 16) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Desk.inset,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: DeskGroup([start, ?end])),
                  ?menu,
                ],
              ),
              details,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.group,
          children: [
            start,
            Expanded(child: details),
            ?end,
            ?menu,
          ],
        );
      },
    );
  }

  Widget _date(BuildContext context, String value, String? caption) {
    final day = SchoolDates.parse(value)!;
    final language = context.labels.language;
    final month = review || row.date.substring(0, 4) != row.end.substring(0, 4)
        ? DateFormat.yMMM(language)
        : DateFormat.MMM(language);
    return Semantics(
      excludeSemantics: true,
      label: [
        ?caption,
        MaterialLocalizations.of(context).formatFullDate(day),
      ].join(', '),
      child: Container(
        width: Desk.dayColumn,
        padding: const EdgeInsets.symmetric(vertical: Desk.related),
        decoration: BoxDecoration(
          color: context.colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(Desk.panelRadius),
        ),
        child: Column(
          children: [
            if (caption != null)
              Text(caption.toUpperCase(), style: context.type.bodySmall),
            Text('${day.day}', style: context.type.headlineLarge),
            Text(
              month.format(day).toUpperCase(),
              textAlign: TextAlign.center,
              style: context.type.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _kind(BuildContext context) {
    final c = context.colors;
    final (icon, tone) = switch (row.type) {
      'holiday' => (Icons.outlined_flag, c.tone(DeskTone.danger)),
      'vacation' => (Icons.beach_access_outlined, c.tone(DeskTone.info)),
      'closure' => (Icons.error_outline, c.tone(DeskTone.warning)),
      _ => (
        Icons.celebration_outlined,
        (ink: c.primary, fill: c.selectionFill),
      ),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: tone.fill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Desk.related,
          vertical: Desk.micro,
        ),
        child: _fact(context, icon, context.labels.kind(row.type), tone.ink),
      ),
    );
  }

  Widget _fact(BuildContext context, IconData icon, String text, [Color? ink]) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Desk.micro,
      children: [
        Icon(icon, size: 14, color: ink ?? context.colors.onSurfaceVariant),
        Flexible(
          child: Text(
            text,
            style: context.type.bodySmall?.copyWith(color: ink),
          ),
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
