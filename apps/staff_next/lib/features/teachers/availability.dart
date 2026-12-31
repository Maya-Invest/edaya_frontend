import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';

const availabilityTouches = ['availability', 'timetable', 'teachers'];

/// Rights over who may open what in the whole school.
bool administers(Workspace work) =>
    work.scopes('ACCESS_CONTROL_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;

/// "Tuesday, 08:00 – 10:00" or "3 Feb 08:00 – 5 Feb 18:00", in school time.
String awayText(Workspace work, Json rule, Lang lang) {
  if (rule['recurrence'] == 'weekly') {
    final day = rule.opt('effectiveFrom') == null ? schoolToday(work) : rule.day('effectiveFrom');
    return '${weekdayName(rule.s('dayOfWeek'), lang.t)}, '
        '${schoolClock(work, day, rule.s('startTime'))} – ${schoolClock(work, day, rule.s('endTime'))}';
  }
  final a = rule.at('startsAt'), b = rule.at('endsAt');
  if (a == null || b == null) return '';
  final from = wallClock(work, a), to = wallClock(work, b);
  String time(DateTime at) => clockText(at.hour * 60 + at.minute);
  return dayKey(from) == dayKey(to)
      ? '${lang.longDay(dayKey(from))}, ${time(from)} – ${time(to)}'
      : '${lang.day(dayKey(from))} ${time(from)} – ${lang.day(dayKey(to))} ${time(to)}';
}

/// When a teacher cannot teach. The timetable warns about it.
class TeacherAvailability extends StatelessWidget {
  const TeacherAvailability(this.bench, this.person, {super.key});
  final Bench bench;
  final Json person;

  static Future<List<Json>> load(Workspace work, String teacher) async => [
    for (final row in await work.client.teacherUnavailabilities.listAll({
      'teacherId': teacher,
      'academicYearId': work.yearId,
    }))
      if (row['academicYearId'] == work.yearId) row,
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final manages = administers(work);
    return Reads<List<Json>>(
      key: ValueKey(person.id),
      topics: const ['availability'],
      load: () => load(work, person.id),
      builder: (context, rules) {
        final weekly = rules.where((r) => r['recurrence'] == 'weekly').toList()
          ..sort((a, b) {
            final day = weekdayKeys
                .indexOf(a.s('dayOfWeek'))
                .compareTo(weekdayKeys.indexOf(b.s('dayOfWeek')));
            return day != 0 ? day : a.s('startTime').compareTo(b.s('startTime'));
          });
        final once = rules.where((r) => r['recurrence'] != 'weekly').toList()
          ..sort((a, b) => a.s('startsAt').compareTo(b.s('startsAt')));
        Widget line(Json rule) => Row(
          children: [
            Expanded(
              child: TwoLine(
                awayText(work, rule, lang),
                [
                  ?rule.opt('reason'),
                  if (rule['recurrence'] == 'weekly' && rule.opt('effectiveFrom') != null)
                    '${lang.date(rule.day('effectiveFrom'), utc: true)} – ${lang.date(rule.day('effectiveUntil'), utc: true)}',
                ].join(' · '),
              ),
            ),
            if (manages) ...[
              Tooltip(
                message: rule['isActive'] == false
                    ? t('Not taken into account', 'Non prise en compte')
                    : t('Taken into account', 'Prise en compte'),
                child: Semantics(
                  label: awayText(work, rule, lang),
                  child: Switch(
                    value: rule['isActive'] != false,
                    onChanged: (on) => runNow(
                      context,
                      () async {
                        await work.client.teacherUnavailabilities.save({...rule, 'isActive': on});
                        if (context.mounted) context.session.touch(availabilityTouches);
                      },
                      done: on
                          ? t('Taken into account.', 'Prise en compte.')
                          : t('Paused.', 'Suspendue.'),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: t('Edit', 'Modifier'),
                iconSize: 18,
                onPressed: () => bench.act('away', on: rule.id),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: t('Delete', 'Supprimer'),
                iconSize: 18,
                onPressed: () => _remove(context, rule),
                icon: const Icon(Icons.delete_outline),
              ),
            ] else if (rule['isActive'] == false)
              StatusPill(t('Paused', 'Suspendue')),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              t('Unavailable times', 'Créneaux d’indisponibilité'),
              trailing: !manages
                  ? null
                  : TextButton.icon(
                      onPressed: () => bench.act('away'),
                      icon: const Icon(Icons.add, size: 17),
                      label: Text(t('Add a time', 'Ajouter un créneau')),
                    ),
              children: [
                Text(
                  t(
                    'The timetable warns when a lesson falls in one of these times.',
                    'L’emploi du temps prévient lorsqu’un cours tombe sur l’un de ces créneaux.',
                  ),
                  style: context.type.bodySmall,
                ),
              ],
            ),
            SectionCard(
              t('Every week', 'Chaque semaine'),
              children: [
                if (weekly.isEmpty) Text(t('None', 'Aucun'), style: context.type.bodySmall),
                Ruled(gap: 2, [for (final rule in weekly) line(rule)]),
              ],
            ),
            SectionCard(
              t('On given days', 'À des dates précises'),
              children: [
                if (once.isEmpty) Text(t('None', 'Aucun'), style: context.type.bodySmall),
                Ruled(gap: 2, [for (final rule in once) line(rule)]),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _remove(BuildContext context, Json rule) async {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final sure = await confirm(
      context,
      title: t('Delete this time?', 'Supprimer ce créneau ?'),
      detail: awayText(work, rule, context.lang),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runNow(context, () async {
      await work.client.teacherUnavailabilities.delete(id: rule.id);
      session.touch(availabilityTouches);
    }, done: t('Deleted.', 'Supprimé.'));
  }
}

class AwayForm extends StatelessWidget {
  const AwayForm(this.bench, this.person, {super.key});
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) => FormRead<Json?>(
    bench,
    load: () async => bench.subject == null
        ? null
        : (await TeacherAvailability.load(
                context.work,
                person.id,
              )).where((r) => r.id == bench.subject).firstOrNull ??
              (throw ApiError(404, null)),
    builder: (context, rule) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      final first = work.year?.day('startDate') ?? '', last = work.year?.day('endDate') ?? '';
      final today = schoolToday(work);
      final near = first.isNotEmpty && today.compareTo(first) < 0
          ? first
          : last.isNotEmpty && today.compareTo(last) > 0
          ? last
          : today;
      final from = rule?.opt('effectiveFrom') == null ? first : rule!.day('effectiveFrom');
      final until = rule?.opt('effectiveUntil') == null ? last : rule!.day('effectiveUntil');
      DateTime? local(String key) => rule?.at(key) == null ? null : wallClock(work, rule!.at(key)!);
      String clock(DateTime? at, String other) =>
          at == null ? other : clockText(at.hour * 60 + at.minute);
      final a = local('startsAt'), b = local('endsAt');
      bool weekly(FormValues v) => v['recurrence'] == 'weekly';
      return FormPanel.on(
        bench,
        title: rule == null
            ? t('When are they unavailable?', 'Quand est-il ou elle indisponible ?')
            : t('Change this time', 'Modifier ce créneau'),
        subtitle: Text(personName(person)),
        submit: t('Save', 'Enregistrer'),
        done: t('Saved.', 'Enregistré.'),
        allowUnchanged: rule == null,
        items: [
          ChoiceItem(
            'recurrence',
            t('How often', 'Fréquence'),
            initial: rule?.opt('recurrence') ?? 'weekly',
            options: {
              'weekly': t('Every week', 'Chaque semaine'),
              'one_off': t('On given days', 'À des dates précises'),
            },
          ),
          ChoiceItem(
            'dayOfWeek',
            t('Day', 'Jour'),
            initial: rule?.opt('dayOfWeek') ?? 'monday',
            options: {for (final key in weekdayKeys) key: weekdayName(key, t)},
            when: weekly,
          ),
          PairItem(
            TimeItem(
              'startTime',
              t('From', 'De'),
              initial: rule?.opt('startTime') == null
                  ? '08:00'
                  : schoolClock(work, from, rule!.s('startTime')),
            ),
            TimeItem(
              'endTime',
              t('To', 'À'),
              initial: rule?.opt('endTime') == null
                  ? '09:00'
                  : schoolClock(work, from, rule!.s('endTime')),
            ),
            when: weekly,
          ),
          PairItem(
            DateItem('from', t('Starting', 'À partir du'), initial: from),
            DateItem('until', t('Until', 'Jusqu’au'), initial: until),
            when: weekly,
          ),
          PairItem(
            DateItem('firstDay', t('From', 'Du'), initial: a == null ? near : dayKey(a)),
            TimeItem('firstTime', t('At', 'À'), initial: clock(a, '08:00')),
            when: (v) => !weekly(v),
          ),
          PairItem(
            DateItem('lastDay', t('To', 'Au'), initial: b == null ? near : dayKey(b)),
            TimeItem('lastTime', t('At', 'À'), initial: clock(b, '18:00')),
            when: (v) => !weekly(v),
          ),
          TextItem(
            'reason',
            t('Reason', 'Motif'),
            initial: rule?.s('reason') ?? '',
            required: false,
          ),
        ],
        onSubmit: (values) async {
          final often = weekly(values);
          final start = values.s(often ? 'from' : 'firstDay');
          final end = values.s(often ? 'until' : 'lastDay');
          final opens = minutesOf(values.s(often ? 'startTime' : 'firstTime'))!;
          final closes = minutesOf(values.s(often ? 'endTime' : 'lastTime'))!;
          if (start.compareTo(end) > 0 || (often || start == end) && opens >= closes) {
            throw Refusal(
              t('The end must come after the start.', 'La fin doit venir après le début.'),
            );
          }
          if (last.isNotEmpty && start.compareTo(last) > 0 ||
              first.isNotEmpty && end.compareTo(first) < 0) {
            throw Refusal(
              t(
                'These dates are outside the open school year.',
                'Ces dates sont hors de l’année scolaire ouverte.',
              ),
            );
          }
          await work.client.teacherUnavailabilities.save({
            'id': rule?.id ?? values.s(PanelForm.identity),
            'teacherId': person.id,
            'academicYearId': work.yearId,
            'recurrence': values['recurrence'],
            'dayOfWeek': often ? values['dayOfWeek'] : null,
            'startTime': often ? serverClock(work, start, values.s('startTime')) : null,
            'endTime': often ? serverClock(work, start, values.s('endTime')) : null,
            'effectiveFrom': often ? '${start}T00:00:00.000Z' : null,
            'effectiveUntil': often ? '${end}T00:00:00.000Z' : null,
            'startsAt': often
                ? null
                : schoolInstant(work, start, values.s('firstTime')).toIso8601String(),
            'endsAt': often
                ? null
                : schoolInstant(work, end, values.s('lastTime')).toIso8601String(),
            'reason': values.opt('reason'),
            'isActive': rule?['isActive'] ?? true,
          });
          session.touch(availabilityTouches);
        },
      );
    },
  );
}
