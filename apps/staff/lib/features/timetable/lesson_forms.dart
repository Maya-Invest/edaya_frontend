import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import 'timetable.dart';

const _touches = ['timetable', 'assessments'];

/// `2027-02-06T09:15`, as the board hands it over.
(String day, String time)? _dropped(String? value) {
  final parts = (value ?? '').split('T');
  return parts.length == 2 && dayOf(parts[0]) != null && minutesOf(parts[1]) != null
      ? (parts[0], parts[1])
      : null;
}

String _offerCheck(FormValues v, String Function(String, String) t) =>
    t('The end must be after the start.', 'La fin doit être après le début.');

/// Says what the chosen time runs into before anything is saved: a holiday,
/// another lesson, an absent teacher. The school decides whether an overlap
/// is refused, so the text tells which of the two it is.
class _Consequences extends StatelessWidget {
  const _Consequences(this.table, this.values, {this.event});
  final Timetable table;
  final FormValues values;
  final Happening? event;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final spans = _spans(work, table, values);
    if (spans.isEmpty) return const SizedBox.shrink();
    final offering = values.opt('subject') ?? event?.offering;
    final weekly = values['kind'] == 'weekly';
    final strict = work.school.on('enforceScheduleConflicts');
    final clashes = <Happening>{for (final (a, b) in spans) ...table.clashes(a, b, event?.id)};
    final away = spans.where((s) => table.teacherAway(offering, s.$1, s.$2)).length;
    final closed = !weekly && values.opt('day') != null && table.closed(values.s('day'));
    String when(Happening e) {
      final at = wallClock(work, e.start);
      return '${lang.day(dayKey(at))} ${clockText(at.hour * 60 + at.minute)}';
    }

    final outcome = strict
        ? t(
            'Your school refuses overlaps, so this cannot be saved.',
            'Votre école refuse les chevauchements : l’enregistrement sera refusé.',
          )
        : t(
            'Your school allows overlaps, so you can still save.',
            'Votre école autorise les chevauchements : vous pouvez enregistrer.',
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (weekly)
          Text(
            t(
              '${spans.length} lessons will be planned until the end of the year. Holidays are skipped.',
              '${spans.length} séances seront prévues jusqu’à la fin de l’année. Les jours fermés sont sautés.',
            ),
            style: context.type.bodySmall,
          ),
        if (closed)
          Notice(
            t('The school is closed that day.', 'L’école est fermée ce jour-là.'),
            tone: Tone.danger,
          ),
        if (clashes.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          Notice(
            [
              clashes.length == 1
                  ? t(
                      'The class already has ${clashes.first.subject.isEmpty ? clashes.first.title : clashes.first.subject} at that time (${when(clashes.first)}).',
                      'La classe a déjà ${clashes.first.subject.isEmpty ? clashes.first.title : clashes.first.subject} à cette heure (${when(clashes.first)}).',
                    )
                  : t(
                      'The class is already busy on ${clashes.length} of these dates, first on ${when(clashes.first)}.',
                      'La classe est déjà occupée à ${clashes.length} de ces dates, la première le ${when(clashes.first)}.',
                    ),
              outcome,
            ].join(' '),
            tone: strict ? Tone.danger : Tone.warn,
          ),
        ],
        _Elsewhere(
          table,
          offering: offering,
          spans: spans,
          except: event?.id,
          builder: (found, classes) {
            final name = classes[found.first.classId] ?? t('another class', 'une autre classe');
            return Notice(
              [
                found.length == 1
                    ? t(
                        'The teacher already teaches $name at that time (${when(found.first)}).',
                        'L’enseignant a déjà cours avec $name à cette heure (${when(found.first)}).',
                      )
                    : t(
                        'The teacher already teaches on ${found.length} of these dates, first $name on ${when(found.first)}.',
                        'L’enseignant a déjà cours à ${found.length} de ces dates, d’abord avec $name le ${when(found.first)}.',
                      ),
                outcome,
              ].join(' '),
              tone: strict ? Tone.danger : Tone.warn,
            );
          },
        ),
        if (away > 0) ...[
          const SizedBox(height: Gap.sm),
          Notice(
            weekly
                ? t(
                    'The teacher is unavailable on $away of these dates.',
                    'L’enseignant est indisponible à $away de ces dates.',
                  )
                : t(
                    'The teacher is unavailable at that time.',
                    'L’enseignant est indisponible à cette heure.',
                  ),
            tone: Tone.warn,
          ),
        ],
      ],
    );
  }
}

/// Looks at what the teacher already teaches in other classes.
class _Elsewhere extends StatefulWidget {
  const _Elsewhere(
    this.table, {
    required this.offering,
    required this.spans,
    required this.except,
    required this.builder,
  });
  final Timetable table;
  final String? offering, except;
  final List<(DateTime, DateTime)> spans;
  final Widget Function(List<Happening> found, Map<String, String> classes) builder;

  @override
  State<_Elsewhere> createState() => _ElsewhereState();
}

class _ElsewhereState extends State<_Elsewhere> {
  String? _asked;
  Future<(List<Happening>, Map<String, String>)>? _read;

  Future<(List<Happening>, Map<String, String>)> _load() async {
    final book = context.book;
    final found = await widget.table.taughtElsewhere(widget.offering, widget.spans, widget.except);
    var classes = const <String, String>{};
    if (found.isNotEmpty) {
      try {
        classes = namesOf(await book.classes());
      } catch (_) {
        // Shown without the class name.
      }
    }
    return (found, classes);
  }

  @override
  Widget build(BuildContext context) {
    final question = '${widget.offering} ${widget.spans}';
    if (question != _asked) {
      _asked = question;
      _read = _load();
    }
    return FutureBuilder(
      future: _read,
      builder: (context, answer) {
        final data = answer.data;
        if (answer.connectionState != ConnectionState.done || data == null || data.$1.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: Gap.sm),
          child: widget.builder(data.$1, data.$2),
        );
      },
    );
  }
}

/// Every occurrence the form would create, as instants.
List<(DateTime, DateTime)> _spans(Workspace work, Timetable table, FormValues v) {
  final from = minutesOf(v.s('start')), to = minutesOf(v.s('end'));
  if (from == null || to == null || to <= from) return const [];
  (DateTime, DateTime) at(DateTime day) => (
    schoolInstant(work, dayKey(day), v.s('start')),
    schoolInstant(work, dayKey(day), v.s('end')),
  );
  if (v['kind'] != 'weekly') {
    final day = dayOf(v.opt('day'));
    return day == null ? const [] : [at(day)];
  }
  final first = dayOf(work.year?.day('startDate')), last = dayOf(work.year?.day('endDate'));
  final weekday = weekdayKeys.indexOf(v.s('weekday')) + 1;
  if (first == null || last == null || weekday == 0) return const [];
  return [
    for (
      var day = addDays(first, (weekday - first.weekday) % 7);
      !day.isAfter(last);
      day = addDays(day, 7)
    )
      if (!table.closed(dayKey(day))) at(day),
  ];
}

List<FormItem> _times(BuildContext context, String start, String end) {
  final t = context.t;
  return [
    PairItem(
      TimeItem('start', t('Starts', 'Début'), initial: start),
      TimeItem('end', t('Ends', 'Fin'), initial: end),
    ),
    ViewItem(
      (context, _) => Text(
        t(
          'School time (${context.work.timeZone ?? 'UTC'})',
          'Heure de l’école (${context.work.timeZone ?? 'UTC'})',
        ),
        style: context.type.labelSmall,
      ),
    ),
  ];
}

Json? _termOf(Workspace work, String day) => work.periods
    .where((p) => p.day('startDate').compareTo(day) <= 0 && p.day('endDate').compareTo(day) >= 0)
    .firstOrNull;

void _checkTimes(FormValues v, String Function(String, String) t) {
  final from = minutesOf(v.s('start')), to = minutesOf(v.s('end'));
  if (from == null || to == null || to <= from) throw Refusal(_offerCheck(v, t));
}

/// One lesson, a weekly lesson or an assessment.
Widget newLesson(BuildContext context, Bench bench, Timetable table, DateTime monday) {
  final t = context.t;
  final lang = context.lang;
  final work = context.work;
  final session = context.session;
  final classId = table.group.id;
  final (day, time) =
      _dropped(bench.subject) ??
      (() {
        final today = dayOf(schoolToday(work))!;
        return (dayKey(mondayOf(today) == monday ? today : monday), '08:00');
      })();
  final assesses = table.group.allows('ASSESSMENT_MANAGE', anySubject: true);
  final from = minutesOf(time)!;
  final taught = {
    for (final e in table.offerings.entries)
      if (table.allows('TIMETABLE_MANAGE', e.key)) e.key: catalogLabel(e.value, lang.code),
  };
  return FormPanel.on(
    bench,
    key: ValueKey((classId, monday, bench.subject)),
    title: t('Add to the timetable', 'Ajouter à l’emploi du temps'),
    subtitle: Text(table.group.name),
    submit: t('Add', 'Ajouter'),
    done: t('Added to the timetable.', 'Ajouté à l’emploi du temps.'),
    draft: 'lesson-$classId',
    items: [
      ChoiceItem(
        'kind',
        t('What', 'Quoi'),
        initial: 'lesson',
        options: {
          'lesson': t('One lesson', 'Une séance'),
          'weekly': t('A lesson every week', 'Un cours chaque semaine'),
          if (assesses) 'quiz': t('An assessment in class', 'Une évaluation en classe'),
        },
      ),
      PickItem.of(
        'subject',
        t('Subject', 'Matière'),
        options: [for (final e in taught.entries) Pick(e.key, e.value)],
        help: taught.isEmpty
            ? t(
                'This class offers no subject you can plan.',
                'Cette classe ne propose aucune matière que vous pouvez planifier.',
              )
            : null,
      ),
      DateItem(
        'day',
        t('Day', 'Jour'),
        initial: day,
        first: work.year?.day('startDate'),
        last: work.year?.day('endDate'),
        when: (v) => v['kind'] != 'weekly',
      ),
      ChoiceItem(
        'weekday',
        t('Every', 'Chaque'),
        initial: weekdayKeys[dayOf(day)!.weekday - 1],
        options: {for (final key in weekdayKeys) key: weekdayName(key, t)},
        when: (v) => v['kind'] == 'weekly',
      ),
      ..._times(context, time, clockText((from + 60).clamp(0, 1439))),
      TextItem(
        'title',
        t('Title', 'Intitulé'),
        required: false,
        // A lesson takes the name of its subject, until it is edited.
        when: (v) => v['kind'] == 'quiz',
        help: t('Leave empty to use the subject.', 'Laissez vide pour reprendre la matière.'),
      ),
      PairItem(
        TextItem(
          'max',
          t('Marked out of', 'Notée sur'),
          initial: '20',
          kind: const TextInputType.numberWithOptions(decimal: true),
          check: _positive(t),
        ),
        TextItem(
          'coefficient',
          t('Coefficient', 'Coefficient'),
          initial: '1',
          kind: const TextInputType.numberWithOptions(decimal: true),
          check: _positive(t),
        ),
        when: (v) => v['kind'] == 'quiz',
      ),
      ViewItem((context, values) => _Consequences(table, values)),
    ],
    onSubmit: (values) async {
      _checkTimes(values, t);
      final kind = values.s('kind');
      final offering = values.s('subject');
      final title = values.opt('title') ?? table.offerings[offering] ?? '';
      final form = values.s(PanelForm.identity);
      if (kind != 'weekly' && table.closed(values.s('day'))) {
        throw Refusal(
          t(
            'The school is closed that day. Choose another one.',
            'L’école est fermée ce jour-là. Choisissez-en un autre.',
          ),
        );
      }
      final details = {
        'id': form,
        'classGroupId': classId,
        'classSubjectId': offering,
        'title': title,
        'createdAt': session.momentOf(form),
      };
      if (kind == 'quiz') {
        final term = _termOf(work, values.s('day'));
        if (term == null) {
          throw Refusal(
            t(
              'That day is outside every term, so an assessment cannot be planned.',
              'Ce jour est hors de toute période : impossible d’y prévoir une évaluation.',
            ),
          );
        }
        if (!table.allows('ASSESSMENT_MANAGE', offering)) {
          throw Refusal(
            t(
              'You cannot create assessments in this subject.',
              'Vous ne pouvez pas créer d’évaluation dans cette matière.',
            ),
          );
        }
        await session.run('create-assessment', {
          ...details,
          'kind': 'quiz',
          'periodId': term.id,
          'startsAt': schoolInstant(work, values.s('day'), values.s('start')).toIso8601String(),
          'endsAt': schoolInstant(work, values.s('day'), values.s('end')).toIso8601String(),
          'coefficient': decimalOf(values.s('coefficient')),
          'maxScore': decimalOf(values.s('max')),
          'attachments': const <Json>[],
        }, touches: _touches);
        return;
      }
      final weekly = kind == 'weekly';
      final sample = weekly ? work.year?.day('startDate') ?? day : values.s('day');
      await session.run('save-schedule', {
        'materialize': true,
        'schedule': {
          ...details,
          'schoolId': work.schoolId,
          'scheduleKind': 'lesson',
          'isRecurring': weekly,
          'startTime': serverClock(work, sample, values.s('start')),
          'endTime': serverClock(work, sample, values.s('end')),
          if (weekly)
            'dayOfWeek': values['weekday']
          else
            'specificDate': '${values.s('day')}T00:00:00.000Z',
        },
      }, touches: _touches);
    },
    onDone: () => bench.setFilter({}),
  );
}

String? Function(String) _positive(String Function(String, String) t) =>
    (value) => (decimalOf(value) ?? 0) > 0
    ? null
    : t('Enter a number above zero.', 'Saisissez un nombre supérieur à zéro.');

/// `12,5` and `12.5` are the same number.
num? decimalOf(String value) {
  final number = num.tryParse(value.trim().replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''));
  return number == null || !number.isFinite ? null : number;
}

Widget moveLesson(BuildContext context, Bench bench, Timetable table, Happening event) {
  final t = context.t;
  final work = context.work;
  final start = wallClock(work, event.start), end = wallClock(work, event.end);
  final length = end.difference(start).inMinutes;
  final (day, time) =
      _dropped(bench.subject) ?? (dayKey(start), clockText(start.hour * 60 + start.minute));
  final from = minutesOf(time)!;
  return FormPanel.on(
    bench,
    title: t('Move the lesson', 'Déplacer la séance'),
    subtitle: Text(
      t(
        '${event.subject} · now ${context.lang.longDay(dayKey(start))}, ${clockText(start.hour * 60 + start.minute)}',
        '${event.subject} · actuellement ${context.lang.longDay(dayKey(start))}, ${clockText(start.hour * 60 + start.minute)}',
      ),
    ),
    submit: t('Move', 'Déplacer'),
    done: t('Lesson moved.', 'Séance déplacée.'),
    // Dropping it on the board already is a change.
    allowUnchanged: bench.subject != null,
    items: [
      DateItem(
        'day',
        t('Day', 'Jour'),
        initial: day,
        first: work.year?.day('startDate'),
        last: work.year?.day('endDate'),
      ),
      ..._times(context, time, clockText((from + length).clamp(0, 1439))),
      ViewItem((context, values) => _Consequences(table, values, event: event)),
    ],
    onSubmit: (values) async {
      _checkTimes(values, t);
      if (table.closed(values.s('day'))) {
        throw Refusal(
          t(
            'The school is closed that day. Choose another one.',
            'L’école est fermée ce jour-là. Choisissez-en un autre.',
          ),
        );
      }
      await context.session.run('reschedule-occurrence', {
        'lessonSessionId': event.id,
        'startsAt': schoolInstant(work, values.s('day'), values.s('start')).toIso8601String(),
        'endsAt': schoolInstant(work, values.s('day'), values.s('end')).toIso8601String(),
      }, touches: _touches);
    },
  );
}

Widget editLesson(BuildContext context, Bench bench, Timetable table, Happening event) {
  final t = context.t;
  final lang = context.lang;
  return FormPanel.on(
    bench,
    title: t('Edit the lesson', 'Modifier la séance'),
    subtitle: Text(context.lang.longDay(dayKey(wallClock(context.work, event.start)))),
    submit: t('Save', 'Enregistrer'),
    done: t('Lesson changed.', 'Séance modifiée.'),
    allowUnchanged: false,
    items: [
      PickItem.of(
        'subject',
        t('Subject', 'Matière'),
        initial: event.offering ?? '',

        options: [
          for (final e in table.offerings.entries)
            if (table.allows('TIMETABLE_MANAGE', e.key))
              Pick(e.key, catalogLabel(e.value, lang.code)),
        ],
      ),
      TextItem('title', t('Title', 'Intitulé'), initial: event.title),
    ],
    onSubmit: (values) => context.session.run('update-lesson-session', {
      'lessonSessionId': event.id,
      'displayLabel': values.s('title'),
      'classSubjectId': values.s('subject'),
    }, touches: _touches),
  );
}
