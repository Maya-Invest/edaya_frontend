import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../classes/class_head.dart';
import '../shared/list_bench.dart';
import '../timetable/timetable.dart';
import '../timetable/week_board.dart';

/// How far the roll of one lesson is.
enum RollState { sent, started, missing }

/// The lessons of one week that have started, each with its roll. A roll that
/// nobody took is listed too, since it is the one to look for.
class LessonRolls extends StatelessWidget {
  const LessonRolls(this.classId, {super.key});
  final String classId;

  @override
  Widget build(BuildContext context) => BenchScope(
    base: '/classes/${Uri.encodeComponent(classId)}/attendance',
    builder: (context, bench) => Reads<Timetable>(
      key: ValueKey(classId),
      topics: const ['timetable'],
      load: () => Timetable.load(context.work, classId),
      waiting: _frame(context, body: const LoadingState()),
      failed: (context, error, retry) => _frame(
        context,
        body: forbidden(error)
            ? EmptyState(
                icon: Icons.lock_outline,
                title: context.t(
                  'This class marks attendance lesson by lesson',
                  'Cette classe fait l’appel à chaque séance',
                ),
                detail: context.t(
                  'Your access does not include its timetable.',
                  'Vos droits ne comprennent pas son emploi du temps.',
                ),
              )
            : FailedState(message: describeRead(error, context.t), retry: retry),
      ),
      builder: (context, table) => _week(context, bench, table),
    ),
  );

  Widget _frame(BuildContext context, {required Widget body, List<Widget> filters = const []}) =>
      Workbench(
        title: context.t('Attendance', 'Présences'),
        above: ClassHead(classId, ClassTab.attendance),
        actions: [
          IconButton(
            tooltip: context.t('Refresh', 'Actualiser'),
            onPressed: () => context.session.touch(const ['attendance', 'timetable']),
            icon: const Icon(Icons.refresh),
          ),
        ],
        filters: filters,
        body: body,
      );

  Widget _week(BuildContext context, Bench bench, Timetable table) {
    final t = context.t;
    final work = context.work;
    final monday = openingWeek(work, bench.filterOrNull('week'));
    final state = bench.filterOrNull('completion');
    final names = {
      RollState.sent: t('Sent', 'Envoyé'),
      RollState.started: t('Started', 'En cours'),
      RollState.missing: t('No roll', 'Appel non fait'),
    };
    final started = startedLessons(work, table.events, monday, now());
    return _frame(
      context,
      filters: [
        WeekBar(
          monday: monday,
          today: dayOf(schoolToday(work)),
          first: dayOf(work.year?.day('startDate')),
          last: dayOf(work.year?.day('endDate')),
          onChanged: (day) => bench.setFilter({'week': dayKey(day)}),
        ),
        ChoiceFilter<String>(
          label: t('State', 'État'),
          value: state,
          options: {for (final MapEntry(:key, :value) in names.entries) key.name: value},
          onChanged: (value) => bench.setFilter({'completion': value}),
        ),
      ],
      body: started.isEmpty
          ? EmptyState(
              icon: Icons.how_to_reg_outlined,
              title: t('No lesson to mark this week', 'Aucune séance à pointer cette semaine'),
              detail: t(
                'A lesson appears here once it has started.',
                'Une séance apparaît ici dès qu’elle a commencé.',
              ),
            )
          : Reads<List<Json>>(
              key: ValueKey('${dayKey(monday)} ${started.length}'),
              topics: const ['attendance'],
              load: () => rolls(work, started),
              builder: (context, rows) => _list(context, [
                for (final row in rows)
                  if (state == null || (row['state'] as RollState).name == state) row,
              ], names),
            ),
    );
  }

  Widget _list(BuildContext context, List<Json> rows, Map<RollState, String> names) {
    final t = context.t;
    final lang = context.lang;
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.filter_alt_off_outlined,
        title: t('Nothing matches these filters', 'Aucun résultat avec ces filtres'),
      );
    }
    return RecordList<Json>(
      items: rows,
      idOf: (row) => row.id,
      labelOf: (row) => [
        row.s('title'),
        lang.longDay(row.s('day')),
        row.s('hours'),
        names[row['state']]!,
        if (row['absent'] != null) '${t('Absent', 'Absents')} ${lang.number(row.i('absent'))}',
        if (row['late'] != null) '${t('Late', 'En retard')} ${lang.number(row.i('late'))}',
      ].join(', '),
      groupOf: (row) => lang.longDay(row.s('day')),
      onOpen: (row) => context.nav.open(
        '/classes/${Uri.encodeComponent(classId)}/timetable/${Uri.encodeComponent(row.id)}/attendance',
        {'week': row.s('week')},
      ),
      columns: [
        Col(
          label: t('Lesson', 'Séance'),
          flex: 3,
          cell: (_, row) => TwoLine(catalogLabel(row.s('title'), lang.code), row.s('hours')),
        ),
        Col(
          label: t('Teacher', 'Enseignant'),
          flex: 2,
          from: 620,
          cell: (_, row) => Cell(row.s('teacher')),
        ),
        Col(
          label: t('Absent', 'Absents'),
          width: 90,
          end: true,
          cell: (_, row) => Cell(row['absent'] == null ? '—' : lang.number(row.i('absent'))),
        ),
        Col(
          label: t('Late', 'En retard'),
          width: 90,
          end: true,
          from: 520,
          cell: (_, row) => Cell(row['late'] == null ? '—' : lang.number(row.i('late'))),
        ),
        Col(
          label: t('Roll', 'Appel'),
          width: 140,
          cell: (_, row) => StatusPill(
            names[row['state']]!,
            tone: switch (row['state'] as RollState) {
              RollState.sent => Tone.ok,
              RollState.started => Tone.info,
              RollState.missing => Tone.warn,
            },
          ),
        ),
      ],
    );
  }
}

/// The lessons of a week a roll is expected for, the latest first.
List<DaySlice> startedLessons(
  Workspace work,
  Iterable<Happening> events,
  DateTime monday,
  DateTime at,
) => weekOf(work, [
  for (final e in events)
    if (e.isLesson && !e.cancelled && !e.start.isAfter(at.toUtc())) e,
], monday)..sort((a, b) => b.event.start.compareTo(a.event.start));

/// Each lesson with what was marked. Absences are counted once the roll is
/// sent; until then the teacher may still change them.
Future<List<Json>> rolls(Workspace work, List<DaySlice> lessons) async {
  final keys = [for (final slice in lessons) 'lesson:${slice.event.id}'];
  final found = [
    for (var i = 0; i < keys.length; i += 80)
      ...await work.client.attendanceSheets.listAll({
        'id': {r'$in': keys.skip(i).take(80).toList()},
      }),
  ];
  final sheets = {for (final row in found) row.id: row};
  final sent = [
    for (final row in found)
      if (row['status'] == 'submitted') row.id,
  ];
  final marks = [
    for (var i = 0; i < sent.length; i += 80)
      ...await work.client.attendance.listAll({
        'sheetId': {r'$in': sent.skip(i).take(80).toList()},
      }),
  ];
  int? count(String key, String status) => sheets[key]?['status'] != 'submitted'
      ? null
      : marks.where((row) => row['sheetId'] == key && row['status'] == status).length;
  String clock(int? minutes) => minutes == null ? '' : clockText(minutes);
  return [
    for (final slice in lessons)
      if ('lesson:${slice.event.id}' case final key)
        {
          'id': slice.event.id,
          'day': dayKey(slice.day),
          'week': dayKey(mondayOf(slice.day)),
          'hours': [
            clock(slice.start),
            clock(slice.end),
          ].where((part) => part.isNotEmpty).join(' – '),
          'title': slice.event.subject.isEmpty ? slice.event.title : slice.event.subject,
          'teacher': slice.event.teacher,
          'absent': count(key, 'absent'),
          'late': count(key, 'late'),
          'state': switch (sheets[key]?['status']) {
            'submitted' => RollState.sent,
            null => RollState.missing,
            _ => RollState.started,
          },
        },
  ];
}
