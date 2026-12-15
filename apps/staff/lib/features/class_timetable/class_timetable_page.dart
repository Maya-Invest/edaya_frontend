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
    final c = controller, t = context.t, lang = context.labels.language;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé.', 'Access denied.')));
    }
    final detail = c.record != null || c.showAttendance || c.showLogbook;
    return SingleChildScrollView(
      key: PageStorageKey((
        classId,
        c.record,
        c.tab,
        c.showLogbook ? null : c.modal,
      )),
      child: DeskPage(
        title: [
          t('Emploi du temps', 'Timetable'),
          c.data?.group.name,
        ].whereType<String>().join(' · '),
        refresh: c.editing || c.showLogbook || c.showAttendance
            ? null
            : IconButton(
                onPressed: c.busy ? null : c.refresh,
                tooltip: t('Actualiser', 'Refresh'),
                icon: const Icon(Icons.refresh),
              ),
        primary: c.editing
            ? null
            : detail
            ? TextButton.icon(
                onPressed: () => c.open(null),
                icon: const Icon(Icons.arrow_back),
                label: Text(t('Semaine', 'Week')),
              )
            : c.data?.allows('TIMETABLE_READ') == true
            ? OutlinedButton.icon(
                onPressed: c.busy ? null : () => c.export(lang),
                icon: const Icon(Icons.file_download_outlined),
                label: Text(t('Exporter', 'Export')),
              )
            : null,
        body: result(context, c, (data) {
          if (c.editing) {
            return ScheduleEditor(
              key: ValueKey((
                classId,
                c.modal,
                c.selected?.id,
                c.params['date'],
              )),
            );
          }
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
  }
}

class _WeekView extends LView<ClassTimetableController> {
  const _WeekView();
  @override
  Widget buildView(BuildContext context, ClassTimetableController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    String display(DateTime day) =>
        SchoolDates.displayDate(SchoolDates.iso(day), language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Wrap(
          spacing: Desk.related,
          runSpacing: Desk.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            DeskGroup([
              IconButton(
                onPressed: () => c.offset(-1),
                tooltip: t('Semaine précédente', 'Previous week'),
                icon: const Icon(Icons.chevron_left),
              ),
              OutlinedButton(
                onPressed: () async {
                  c.week(
                    await showDatePicker(
                      context: context,
                      initialDate: c.anchor,
                      firstDate: DateTime(1900),
                      lastDate: DateTime(2199, 12, 31),
                    ),
                  );
                },
                child: Text('${display(c.anchor)} – ${display(c.days.last)}'),
              ),
              IconButton(
                onPressed: () => c.offset(1),
                tooltip: t('Semaine suivante', 'Next week'),
                icon: const Icon(Icons.chevron_right),
              ),
              TextButton(
                onPressed: () => c.week(c.today),
                child: Text(t('Aujourd’hui', 'Today')),
              ),
            ]),
            if (c.manage)
              DeskGroup([
                FilledButton.icon(
                  onPressed: () => c.show('new-session'),
                  icon: const Icon(Icons.add),
                  label: Text(t('Nouvelle séance', 'New session')),
                ),
                OutlinedButton(
                  onPressed: () => c.show('create-schedule'),
                  child: Text(t('Créneau régulier', 'Recurring slot')),
                ),
              ]),
          ],
        ),
        DeskGroup([
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Desk.search),
            child: DeskSearchField(
              field: c.search,
              label: t('Rechercher une séance', 'Search sessions'),
              onChanged: c.type,
              submit: c.submit,
            ),
          ),
          if (c.periods.isNotEmpty)
            SizedBox(
              width: 200,
              child: DropdownButton<String>(
                isExpanded: true,
                value: c.period ?? '',
                onChanged: (v) => c.term(v == '' ? null : v),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(t('Toutes les périodes', 'All terms')),
                  ),
                  for (final p in c.periods)
                    DropdownMenuItem(
                      value: p['id'],
                      child: Text(
                        p['name'] ?? p['label'] ?? '',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
        ]),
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
        if (c.days.every((day) => c.onDay(day, language).isEmpty))
          Text(
            t('Aucune séance cette semaine.', 'No sessions this week.'),
            style: context.type.titleMedium,
          ),
        DeskPanel(
          children: [
            for (final day in c.days) ...[
              if (day != c.anchor) const Divider(height: 1),
              _Day(day),
            ],
          ],
        ),
      ],
    );
  }
}

class _Day extends LView<ClassTimetableController> {
  const _Day(this.day);
  final DateTime day;
  @override
  Widget buildView(BuildContext context, ClassTimetableController controller) {
    final c = controller,
        t = context.t,
        lang = context.labels.language,
        iso = SchoolDates.iso(day);
    final school = c.data!, events = c.onDay(day, lang);
    final label = MaterialLocalizations.of(context).formatMediumDate(day);
    final closed = school.closed(iso);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.type.titleMedium?.copyWith(
            color: day == c.today ? context.colors.primary : null,
          ),
        ),
        for (final row in school.calendar(iso))
          Text(row['title'] ?? row['name'] ?? t('Fermeture', 'Closure')),
      ],
    );
    final slots = events.isEmpty
        ? Text(
            closed
                ? t('Jour non scolaire', 'Non-school day')
                : t('Libre', 'Free'),
            style: context.type.bodySmall,
          )
        : Wrap(
            runSpacing: Desk.related,
            spacing: Desk.related,
            children: [for (final e in events) _Event(e)],
          );
    return DragTarget<TimetableEvent>(
      onWillAcceptWithDetails: (d) {
        final can = !closed && c.canChange(d.data) && iso != d.data.date;
        if (can) c.hover(iso);
        return can;
      },
      onLeave: (_) => c.hover(null),
      onAcceptWithDetails: (d) => c.show('reschedule', event: d.data, day: day),
      builder: (context, _, _) => ColoredBox(
        color: c.hovering(iso)
            ? context.colors.primaryContainer
            : Colors.transparent,
        child: LayoutBuilder(
          builder: (context, box) =>
              box.maxWidth >= 590 &&
                  MediaQuery.textScalerOf(context).scale(14) < 20
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.related,
                  children: [
                    SizedBox(width: 155, child: heading),
                    Expanded(child: slots),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.related,
                  children: [heading, slots],
                ),
        ),
      ),
    );
  }
}

class _Event extends LView<ClassTimetableController> {
  const _Event(this.e);
  final TimetableEvent e;
  @override
  Widget buildView(BuildContext context, ClassTimetableController controller) {
    final c = controller, t = context.t, lang = context.labels.language;
    final title = catalogLabel(e.title, lang);
    final info = [
      if (e.cancelled) t('Annulée', 'Cancelled'),
      if (e.homework) t('Devoir', 'Homework'),
      if (e.kind == 'assessment') t('Évaluation', 'Assessment'),
      if (e.teacher.isNotEmpty) e.teacher,
      if (e.room.isNotEmpty) e.room,
      if (!e.cancelled && c.data!.conflict(e.start, e.end, e.id))
        t('Conflit', 'Overlap'),
    ].join(' · ');
    final card = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: OutlinedButton(
        onPressed: () => c.open(e),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Desk.related),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(e.times, style: context.type.bodySmall),
              Text(title),
              if (info.isNotEmpty) Text(info, style: context.type.bodySmall),
            ],
          ),
        ),
      ),
    );
    return !c.canChange(e)
        ? card
        : LongPressDraggable<TimetableEvent>(
            data: e,
            feedback: Material(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(Desk.related),
                child: Text('${e.times} · $title'),
              ),
            ),
            child: card,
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
            SchoolDates.displayDate(e.date, lang),
            e.times,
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
