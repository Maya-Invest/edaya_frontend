import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/attendance/session_attendance.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_timetable_controller.dart';
import 'schedule_editor.dart';
import 'timetable.dart';
import 'session_logbook.dart';

class ClassTimetablePage extends LScopedView<ClassTimetableController> {
  const ClassTimetablePage(this.classId, {super.key});
  final String classId;
  @override
  List<Object?> get args => [classId];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<ClassTimetableController>(
        () =>
            ClassTimetableController(scope.find<AppShellController>(), classId),
      );
  @override
  Widget buildView(BuildContext context, ClassTimetableController controller) {
    final c = controller, t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé.', 'Access denied.')));
    }
    final detail = c.record != null || c.showAttendance || c.showLogbook;
    Widget page(bool detail) => StaffScrollPage(
      key: PageStorageKey((classId, detail ? c.record : null)),
      child: DeskPage(
        refresh: !detail || c.editing || c.showLogbook || c.showAttendance
            ? null
            : IconButton(
                onPressed: c.busy ? null : c.refresh,
                tooltip: t('Actualiser', 'Refresh'),
                icon: const Icon(Icons.refresh),
              ),
        primary: detail
            ? TextButton.icon(
                onPressed: () => c.open(null),
                icon: const Icon(Icons.arrow_back),
                label: Text(t('Semaine', 'Week')),
              )
            : null,
        body: result(context, c, (data) {
          if (detail) {
            final event = c.selected;
            return event == null
                ? Text(t('Séance introuvable.', 'Session unavailable.'))
                : _Details(event);
          }
          return const _WeekView();
        }),
      ),
    );
    return StaffLayers(
      onClose: () => c.open(null),
      task: c.showAttendance,
      panel: detail ? page(true) : null,
      dialog: c.editing && c.data != null
          ? ScheduleEditor(
              key: ValueKey((
                classId,
                c.modal,
                c.selected?.id,
                c.params['date'],
              )),
            )
          : null,
      onCancel: () => c.show(null),
      scroll: true,
      child: page(false),
    );
  }
}

class _WeekView extends LView<ClassTimetableController> {
  const _WeekView();
  @override
  Widget buildView(BuildContext context, ClassTimetableController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    final table = c.data!, entries = c.visibleWeek(language);
    final sessions = {for (final entry in entries) entry.event.id: entry.event};
    final selected = c.selectedDay(entries);
    final calendar = <DeskEvent>[
      for (final day in c.days)
        for (final (i, row) in table.calendar(SchoolDates.iso(day)).indexed)
          DeskEvent(
            id: 'calendar:${row['id'] ?? i}',
            day: day,
            title: row['title'] ?? row['name'] ?? t('Fermeture', 'Closure'),
            detail: row['isNonSchoolDay'] == true
                ? t('Jour non scolaire', 'Non-school day')
                : '',
            tone: row['isNonSchoolDay'] == true
                ? DeskTone.warning
                : DeskTone.neutral,
            interactive: false,
          ),
      for (final entry in entries) _session(context, table, entry),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskCollectionToolbar(
          search: DeskSearchField(
            field: c.search,
            label: t('Rechercher une séance', 'Search sessions'),
            onChanged: c.type,
            submit: c.submit,
          ),
          filter: c.periods.isEmpty
              ? null
              : DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.period == null ? 0 : 1,
                  children: [
                    for (final p in c.periods)
                      MenuItemButton(
                        onPressed: () => c.term(p['id']),
                        leadingIcon: Icon(
                          p['id'] == c.period ? Icons.check : null,
                        ),
                        child: Text(p['name'] ?? p['label'] ?? ''),
                      ),
                  ],
                ),
          reset: c.period == null ? null : () => c.term(null),
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          summary: context.labels.resultCount(sessions.length),
          primary: c.manage
              ? FilledButton.icon(
                  onPressed: () => c.show('new-session'),
                  icon: const Icon(Icons.add),
                  label: Text(t('Nouvelle séance', 'New session')),
                )
              : null,
          menu: DeskCollectionMenu(
            label: t('Actions du tableau', 'Table actions'),
            commands: {
              t('Actualiser', 'Refresh'): c.busy ? null : c.refresh,
              if (c.manage)
                t('Créneau régulier', 'Recurring slot'): () =>
                    c.show('create-schedule'),
              if (c.data?.allows('TIMETABLE_READ') == true)
                t('Exporter', 'Export'): c.busy
                    ? null
                    : () => c.export(language),
            },
          ),
        ),
        if (c.busy) const LinearProgressIndicator(),
        if (c.notice case final notice?)
          Semantics(
            liveRegion: true,
            child: Text(switch (notice) {
              ScheduleNotice.saved => t(
                'Séance enregistrée.',
                'Schedule saved.',
              ),
              ScheduleNotice.cancelled => t(
                'Séance annulée.',
                'Lesson cancelled.',
              ),
              ScheduleNotice.requested => t(
                'Export demandé.',
                'Export requested.',
              ),
              ScheduleNotice.empty => t(
                'Générez un emploi du temps avant d’exporter le PDF.',
                'Generate a timetable before exporting a PDF.',
              ),
              ScheduleNotice.failed => t(
                'Échec de l’export.',
                'Export failed.',
              ),
            }),
          ),
        if (sessions.isEmpty)
          Text(
            t('Aucune séance cette semaine.', 'No sessions this week.'),
            style: context.type.titleMedium,
          ),
        DeskCalendar(
          selected: selected,
          today: c.today,
          zone: table.zone.name,
          view: DeskCalendarView.week,
          labels: (
            month: t('Mois', 'Month'),
            week: t('Semaine', 'Week'),
            today: t('Aujourd’hui', 'Today'),
            allDay: t('Journée', 'All day'),
            empty: t('Libre', 'Free'),
            previousWeek: t('Semaine précédente', 'Previous week'),
            nextWeek: t('Semaine suivante', 'Next week'),
            count: context.labels.resultCount,
          ),
          events: calendar,
          onSelect: c.week,
          onPickDate: () async {
            final day = await showDatePicker(
              context: context,
              initialDate: selected,
              firstDate: DateTime(1900),
              lastDate: DateTime(2199, 12, 31),
            );
            if (context.mounted) c.week(day);
          },
          onOpen: (item) {
            final event = sessions[item.id];
            if (event == null) return;
            c.week(item.day);
            c.open(event);
          },
          move: !c.manage
              ? null
              : (
                  canDrag: (item) =>
                      sessions.containsKey(item.id) &&
                      c.canChange(sessions[item.id]!),
                  canDrop: (item, day) =>
                      sessions.containsKey(item.id) &&
                      c.canDrop(sessions[item.id]!, day),
                  request: (item, day) {
                    if (sessions[item.id] case final event?) {
                      c.moveTo(event, day);
                    }
                  },
                ),
        ),
      ],
    );
  }

  DeskEvent _session(
    BuildContext context,
    Timetable table,
    TimetableSlice entry,
  ) {
    final e = entry.event, t = context.t;
    final conflict =
        !e.cancelled && !e.homework && table.conflict(e.start, e.end, e.id);
    return DeskEvent(
      id: e.id,
      day: entry.day,
      startMinute: entry.end == null ? null : entry.start,
      endMinute: entry.end,
      pointMinute: entry.end == null ? entry.start : null,
      title: catalogLabel(e.title, context.labels.language),
      blockTitle: e.isLesson && e.subject.isNotEmpty
          ? catalogLabel(e.subject, context.labels.language)
          : null,
      detail: [
        if (e.cancelled) t('Annulée', 'Cancelled'),
        if (e.homework) t('Devoir', 'Homework'),
        if (e.kind == 'assessment') t('Évaluation', 'Assessment'),
        if (conflict) t('Conflit', 'Overlap'),
        if (e.teacher.isNotEmpty) e.teacher,
        if (e.room.isNotEmpty) e.room,
      ].join(' · '),
      tone: e.cancelled
          ? DeskTone.neutral
          : conflict
          ? DeskTone.danger
          : e.homework
          ? DeskTone.warning
          : e.kind == 'assessment'
          ? DeskTone.success
          : DeskTone.info,
    );
  }
}

class _Details extends LView<ClassTimetableController> {
  const _Details(this.e);
  final TimetableEvent e;
  @override
  Widget buildView(BuildContext context, ClassTimetableController controller) {
    final c = controller, t = context.t, lang = context.labels.language;
    final title = catalogLabel(e.title, lang),
        subject = catalogLabel(e.subject, lang);
    final table = c.data!;
    final start = table.civil(e.start), end = table.civil(e.end);
    String date(DateTime day) =>
        SchoolDates.displayDate(SchoolDates.iso(day), lang);
    final selected = c.showAttendance
        ? 'attendance'
        : c.showLogbook
        ? 'logbook'
        : 'details';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(title, style: context.type.titleLarge),
        Text(
          [
            if (subject.isNotEmpty && subject != title) subject,
            date(start),
            if (e.homework)
              clock(start)
            else if (date(start) == date(end))
              '${clock(start)} – ${clock(end)}'
            else
              '${clock(start)} – ${date(end)} ${clock(end)}',
            table.zone.name,
            if (e.cancelled) t('Annulée', 'Cancelled'),
          ].join(' · '),
        ),
        DeskTabs(
          values: {
            'details': t('Détails', 'Details'),
            if (c.canAttend(e)) 'attendance': t('Présences', 'Attendance'),
            if (c.canLog(e)) 'logbook': t('Cahier de textes', 'Logbook'),
          },
          selected: selected,
          onSelected: c.switchTab,
        ),
        if (selected == 'attendance' && c.canAttend(e))
          SessionAttendance(
            key: ValueKey((c.classId, e.id)),
            classId: c.classId,
            sessionId: e.id,
            lesson: e.lesson,
          )
        else if (selected == 'logbook' && c.canLog(e))
          SessionLogbook(e)
        else if (selected != 'details')
          Text(t('Accès indisponible.', 'Access unavailable.'))
        else
          DeskPanel(
            children: [
              Text(
                e.isLesson
                    ? t('Leçon', 'Lesson')
                    : e.homework
                    ? t('Devoir', 'Homework')
                    : t('Évaluation', 'Assessment'),
                style: context.type.titleMedium,
              ),
              Text(
                e.teacher.isEmpty
                    ? t('Enseignant non assigné', 'No teacher assigned')
                    : e.teacher,
              ),
              Text(
                e.room.isEmpty
                    ? t('Salle non attribuée', 'No room assigned')
                    : e.room,
              ),
              if (c.canChange(e))
                DeskGroup([
                  OutlinedButton(
                    onPressed: () => c.show('edit-event', event: e),
                    child: Text(t('Modifier', 'Edit')),
                  ),
                  OutlinedButton(
                    onPressed: () => c.show('reschedule', event: e),
                    child: Text(t('Déplacer', 'Move')),
                  ),
                  TextButton(
                    onPressed: () => c.show('cancel', event: e),
                    child: Text(t('Annuler la séance', 'Cancel lesson')),
                  ),
                ]),
            ],
          ),
      ],
    );
  }
}
