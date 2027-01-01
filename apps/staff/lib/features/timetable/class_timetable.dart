import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../attendance/register.dart';
import '../attendance/writer.dart';
import '../classes/class_head.dart';
import '../shared/document_panel.dart';
import '../shared/list_bench.dart';
import '../teaching/lesson_log.dart';
import 'lesson_forms.dart';
import 'timetable.dart';
import 'week_board.dart';

/// The class's week. A lesson opens beside it with its attendance and its
/// logbook, so a missed roll call is found and filled from here.
class ClassTimetablePage extends StatelessWidget {
  const ClassTimetablePage(this.classId, {super.key});
  final String classId;

  @override
  Widget build(BuildContext context) => BenchScope(
    base: '/classes/${Uri.encodeComponent(classId)}/timetable',
    builder: (context, bench) => Reads<Timetable>(
      key: ValueKey(classId),
      topics: const ['timetable', 'calendar', 'assessments'],
      load: () => Timetable.load(context.work, classId),
      waiting: _frame(context, body: const LoadingState()),
      failed: (context, error, retry) => _frame(
        context,
        body: forbidden(error)
            ? EmptyState(
                icon: Icons.lock_outline,
                title: context.t('No access', 'Accès refusé'),
                detail: describeRead(error, context.t),
              )
            : FailedState(message: describeRead(error, context.t), retry: retry),
      ),
      builder: (context, table) => _page(context, bench, table),
    ),
  );

  Widget _frame(BuildContext context, {required Widget body}) => Workbench(
    title: context.t('Timetable', 'Emploi du temps'),
    above: ClassHead(classId, ClassTab.timetable),
    body: body,
  );

  Widget _page(BuildContext context, Bench bench, Timetable table) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final monday = openingWeek(work, bench.filterOrNull('week'));
    final today = dayOf(schoolToday(work));
    final text = bench.filter('q');
    final manages = table.group.allows('TIMETABLE_MANAGE', anySubject: true);
    final events = [
      for (final e in table.events)
        if (matches(text, [
          e.title,
          e.subject,
          e.teacher,
          e.room,
          catalogLabel(e.subject, lang.code),
          catalogLabel(e.title, lang.code),
        ]))
          e,
    ];
    final slices = weekOf(work, events, monday);
    final selected = table.byId(bench.selectedId);
    return Workbench(
      title: t('Timetable', 'Emploi du temps'),
      above: ClassHead(classId, ClassTab.timetable),
      panelWidth: 520,
      actions: [
        IconButton(
          tooltip: t('Refresh', 'Actualiser'),
          onPressed: () => context.session.touch(const ['timetable']),
          icon: const Icon(Icons.refresh),
        ),
        OutlinedButton.icon(
          onPressed: () => bench.act('print'),
          icon: const Icon(Icons.print_outlined, size: 18),
          label: Text(t('Print', 'Imprimer')),
        ),
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Add', 'Ajouter')),
          ),
      ],
      filters: [
        WeekBar(
          monday: monday,
          today: today,
          first: dayOf(work.year?.day('startDate')),
          last: dayOf(work.year?.day('endDate')),
          onChanged: (day) => bench.setFilter({'week': dayKey(day)}),
        ),
        SearchField(
          value: text,
          hint: t('Subject, teacher or room', 'Matière, enseignant ou salle'),
          onChanged: (value) => bench.setFilter({'q': value.isEmpty ? null : value}),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (slices.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                text.isEmpty
                    ? t('Nothing is planned this week.', 'Rien n’est prévu cette semaine.')
                    : t(
                        'Nothing this week matches your search.',
                        'Rien cette semaine ne correspond à votre recherche.',
                      ),
              ),
            ),
          Expanded(
            child: WeekBoard(
              monday: monday,
              today: today,
              selectedId: bench.selectedId,
              items: [for (final slice in slices) boardItem(context, slice, table: table)],
              marks: {
                for (var i = 0; i < 7; i++)
                  addDays(monday, i): [
                    for (final e in table.calendar(dayKey(addDays(monday, i))))
                      DayMark(
                        e.opt('title') ?? e.opt('name') ?? t('Closed', 'Fermé'),
                        closed: e.on('isNonSchoolDay'),
                      ),
                  ],
              },
              onOpen: (item) => bench.openId(item.id, tab: ''),
              canDrop: (item, day) => !table.closed(dayKey(day)),
              onMove: !manages
                  ? null
                  : (item, day, minute) =>
                        bench.actOn(item.id, 'move', on: '${dayKey(day)}T${clockText(minute)}'),
              onAdd: !manages
                  ? null
                  : (day, minute) => bench.create(on: '${dayKey(day)}T${clockText(minute)}'),
            ),
          ),
        ],
      ),
      onClosePanel: bench.action != null || bench.selectedId == null ? null : bench.close,
      panel: _panel(context, bench, table, selected, monday, manages),
    );
  }

  Widget? _panel(
    BuildContext context,
    Bench bench,
    Timetable table,
    Happening? event,
    DateTime monday,
    bool manages,
  ) {
    final work = context.work;
    if (bench.action == 'print') {
      return DocumentPanel(
        bench,
        template: 'class-timetable.v1',
        source: classId,
        classId: classId,
        name: table.group.name,
      );
    }
    if (bench.selectedId == null) {
      return bench.action == 'new' && manages ? newLesson(context, bench, table, monday) : null;
    }
    if (event == null) {
      return Inspector(
        title: context.t('Lesson', 'Séance'),
        onClose: bench.close,
        child: Notice(
          context.t(
            'This lesson is no longer in the timetable.',
            'Cette séance n’est plus dans l’emploi du temps.',
          ),
          tone: Tone.warn,
        ),
      );
    }
    final changes = event.pending && table.allows('TIMETABLE_MANAGE', event.offering);
    final writer = AttendanceWriter(
      work,
      gradeOf: (id) => id == classId ? table.group.grade : null,
    );
    return switch (bench.action) {
          'move' when changes => moveLesson(context, bench, table, event),
          'edit' when changes => editLesson(context, bench, table, event),
          'log' when table.allows('CLASS_LOGBOOK_MANAGE', event.offering) && !event.cancelled =>
            LessonLogForm(bench, table, event),
          'justify' when writer.readable(classId) => JustificationForm(
            bench,
            Occurrence.lesson(classId, event.id),
            writer,
          ),
          _ => null,
        } ??
        LessonFile(bench, table, event, writer: writer, changes: changes);
  }
}

BoardItem boardItem(BuildContext context, DaySlice slice, {Timetable? table, String? className}) {
  final e = slice.event;
  final t = context.t;
  final code = context.lang.code;
  final clash =
      table != null &&
      !e.cancelled &&
      !e.homework &&
      table.clashes(e.start, e.end, e.id).isNotEmpty;
  final name = catalogLabel(e.title, code), subject = catalogLabel(e.subject, code);
  return BoardItem(
    id: e.id,
    day: slice.day,
    start: slice.start,
    end: slice.end,
    title: e.isLesson && subject.isNotEmpty ? subject : name,
    faded: e.cancelled,
    movable: table != null && e.pending && table.allows('TIMETABLE_MANAGE', e.offering),
    tone: e.cancelled
        ? Tone.neutral
        : clash
        ? Tone.danger
        : e.homework
        ? Tone.warn
        : e.kind == 'assessment'
        ? Tone.info
        : Tone.primary,
    lines: [
      if (e.cancelled) t('Cancelled', 'Annulée'),
      if (e.homework) t('Homework due', 'Devoir à rendre'),
      if (e.kind == 'assessment') t('Assessment', 'Évaluation'),
      if (clash) t('Overlaps another lesson', 'Chevauche une autre séance'),
      ?className,
      if (e.isLesson && name != subject && subject.isNotEmpty) name,
      if (e.teacher.isNotEmpty) e.teacher,
      if (e.room.isNotEmpty) e.room,
    ],
  );
}

class LessonFile extends StatelessWidget {
  const LessonFile(
    this.bench,
    this.table,
    this.event, {
    super.key,
    required this.writer,
    required this.changes,
  });
  final Bench bench;
  final Timetable table;
  final Happening event;
  final AttendanceWriter writer;
  final bool changes;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final e = event;
    final start = wallClock(work, e.start), end = wallClock(work, e.end);
    final sameDay = dayKey(start) == dayKey(end);
    final subject = catalogLabel(e.subject, lang.code);
    final logs =
        e.isLesson &&
        e.offering != null &&
        [
          'CLASS_LOGBOOK_READ',
          'CLASS_LOGBOOK_MANAGE',
          'CLASS_LOGBOOK_VALIDATE',
        ].any((p) => table.allows(p, e.offering));
    final marks =
        e.isLesson &&
        !e.cancelled &&
        ['ATTENDANCE_READ', 'ATTENDANCE_RECORD'].any((p) => table.allows(p, e.offering));
    final tabs = {
      '': t('Details', 'Détails'),
      if (marks) 'attendance': t('Attendance', 'Présences'),
      if (logs) 'logbook': t('Logbook', 'Cahier de textes'),
    };
    final tab = tabs.containsKey(bench.tab) ? bench.tab : '';
    final clashes = e.homework || e.cancelled
        ? const <Happening>[]
        : table.clashes(e.start, e.end, e.id);
    return Inspector(
      cards: true,
      title: subject.isEmpty ? catalogLabel(e.title, lang.code) : subject,
      subtitle: Text(
        [
          lang.longDay(dayKey(start)),
          if (e.homework)
            clockText(start.hour * 60 + start.minute)
          else
            '${clockText(start.hour * 60 + start.minute)} – ${sameDay ? '' : '${lang.day(dayKey(end))} '}${clockText(end.hour * 60 + end.minute)}',
        ].join(' · '),
      ),
      status: [
        if (e.cancelled) StatusPill(t('Cancelled', 'Annulée')),
        if (e.status == 'completed') StatusPill(t('Done', 'Terminée'), tone: Tone.ok),
      ],
      onClose: bench.close,
      tabs: tabs.length < 2 ? null : TabStrip(value: tab, tabs: tabs, onChanged: bench.show),
      actions: [
        if (changes && tab == '') ...[
          FilledButton.tonal(
            onPressed: () => bench.act('move'),
            child: Text(t('Move', 'Déplacer')),
          ),
          OutlinedButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
          TextButton(
            onPressed: () => _cancel(context),
            child: Text(t('Cancel lesson', 'Annuler la séance')),
          ),
          if (e.lesson?.opt('scheduleId') != null)
            TextButton(
              onPressed: () => _deleteWeekly(context),
              child: Text(t('Delete the weekly lesson', 'Supprimer le cours régulier')),
            ),
        ],
      ],
      child: switch (tab) {
        'attendance' => Reads<Json?>(
          key: ValueKey(e.classId),
          topics: const ['classes'],
          load: () => context.book.classById(e.classId),
          builder: (context, group) => group?['attendanceMode'] == 'daily'
              ? Notice(
                  t(
                    'This class takes attendance once a day.',
                    'Cette classe fait l’appel une fois par jour.',
                  ),
                  action: TextButton(
                    onPressed: () => context.nav.open(
                      '/classes/${Uri.encodeComponent(e.classId)}/attendance/daily:${e.classId}:${dayKey(start)}',
                    ),
                    child: Text(t('Open that day', 'Ouvrir cette journée')),
                  ),
                )
              : e.start.isAfter(now().toUtc())
              ? Notice(
                  t('This lesson has not started yet.', 'Cette séance n’a pas encore commencé.'),
                )
              : Register(
                  key: ValueKey(e.id),
                  bench: bench,
                  occurrence: Occurrence.lesson(e.classId, e.id),
                  writer: writer,
                ),
        ),
        'logbook' => LessonLog(bench, table, e),
        _ => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final other in clashes)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Notice(
                  t(
                    'At the same time as ${other.subject.isEmpty ? other.title : other.subject}.',
                    'En même temps que ${other.subject.isEmpty ? other.title : other.subject}.',
                  ),
                  tone: Tone.warn,
                ),
              ),
            SectionCard(
              t('Details', 'Détails'),
              children: [
                Facts([
                  (
                    t('Type', 'Type'),
                    e.isLesson
                        ? t('Lesson', 'Cours')
                        : e.homework
                        ? t('Homework due', 'Devoir à rendre')
                        : t('Assessment', 'Évaluation'),
                  ),
                  if (e.title.isNotEmpty)
                    (t('Title', 'Intitulé'), catalogLabel(e.title, lang.code)),
                  if (!e.homework)
                    (
                      t('Teacher', 'Enseignant'),
                      e.teacher.isEmpty ? t('Nobody assigned', 'Personne') : e.teacher,
                    ),
                  if (!e.homework)
                    (t('Room', 'Salle'), e.room.isEmpty ? t('No room', 'Aucune salle') : e.room),
                  if (e.lesson?.opt('scheduleId') != null && e.lesson?['isException'] == true)
                    (
                      t('Weekly lesson', 'Cours régulier'),
                      t('Moved this week', 'Déplacé cette semaine'),
                    ),
                ]),
                if (!e.isLesson) ...[
                  const SizedBox(height: Gap.md),
                  PanelLink(
                    icon: Icons.assignment_outlined,
                    label: t('Open the assessment', 'Ouvrir l’évaluation'),
                    onTap: () => context.nav.open(
                      '/classes/${Uri.encodeComponent(e.classId)}/evaluations/${Uri.encodeComponent(e.id)}',
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      },
    );
  }

  Future<void> _deleteWeekly(BuildContext context) async {
    final t = context.t;
    final session = context.session;
    final sure = await confirm(
      context,
      title: t('Delete this weekly lesson?', 'Supprimer ce cours régulier ?'),
      detail: t(
        'Its coming lessons leave the timetable of every week. Lessons that took place, or that hold attendance, marks or notes, stay.',
        'Ses prochaines séances disparaissent de toutes les semaines. Celles qui ont eu lieu, ou qui contiennent un appel, des notes ou un cahier de texte, restent.',
      ),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(context, () async {
      await session.desk.client.schedules.delete(id: event.lesson!.s('scheduleId'));
      session.touch(const ['timetable']);
    }, done: t('Weekly lesson deleted.', 'Cours régulier supprimé.'));
    if (gone) bench.close();
  }

  Future<void> _cancel(BuildContext context) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Cancel this lesson?', 'Annuler cette séance ?'),
      detail: t(
        'It stays in the timetable, marked as cancelled. The other weeks do not change.',
        'Elle reste dans l’emploi du temps, marquée annulée. Les autres semaines ne changent pas.',
      ),
      action: t('Cancel lesson', 'Annuler la séance'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runNow(
      context,
      () => context.session.run(
        'cancel-lesson-session',
        {'lessonSessionId': event.id},
        touches: const ['timetable'],
      ),
      done: t('Lesson cancelled.', 'Séance annulée.'),
    );
  }
}
