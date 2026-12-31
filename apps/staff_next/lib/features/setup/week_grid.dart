import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import '../timetable/week_board.dart';
import 'reference_lists.dart' show DeleteBar, shorten;
import 'setup_trail.dart';

const _touches = ['grid', 'timetable'];

/// Any Monday: this board stands for every week of the year.
final _monday = DateTime.utc(2024);

/// "Période 3" is stored in French and shown in the reader's language.
String slotName(String name, Translate t) {
  final match = RegExp(r'^(?:Period|Période) (\d+)$', caseSensitive: false).firstMatch(name.trim());
  if (match != null) return t('Period ${match[1]}', 'Période ${match[1]}');
  return switch (name.trim()) {
    'Récréation' || 'Break' => t('Break', 'Récréation'),
    'Pause déjeuner' || 'Lunch break' => t('Lunch break', 'Pause déjeuner'),
    final other => other,
  };
}

typedef _Row = ({String label, int start, int end, bool rest});

/// The usual school day: eight lessons, two breaks and lunch.
List<_Row> _day({bool morning = false}) {
  const edges = [480, 525, 570, 585, 630, 675, 720, 810, 855, 900, 915, 960];
  var lesson = 0;
  return [
    for (var i = 0; i < (morning ? 6 : 11); i++)
      (
        label: switch (i) {
          2 || 9 => 'Récréation',
          6 => 'Pause déjeuner',
          _ => 'Période ${++lesson}',
        },
        start: edges[i],
        end: edges[i + 1],
        rest: i == 2 || i == 6 || i == 9,
      ),
  ];
}

class WeekGridPage extends StatelessWidget {
  const WeekGridPage({super.key});

  static List<Json> years(Workspace work) => yearsFor(work.catalog, work.member);

  @override
  Widget build(BuildContext context) => BenchScope(
    base: '/configuration/period-grid',
    builder: (context, bench) {
      final t = context.t;
      final work = context.work;
      final all = years(work);
      final year =
          all.where((y) => y.id == bench.filterOrNull('year')).firstOrNull ??
          all.where((y) => y.id == work.yearId).firstOrNull ??
          all.firstOrNull;
      final edits = work.can('SCHOOL_CONFIGURE') && year?['status'] != 'archived';
      if (year == null) {
        return Workbench(
          title: t('Weekly grid', 'Grille horaire'),
          above: const SetupTrail(),
          body: EmptyState(
            icon: Icons.date_range_outlined,
            title: t('Prepare a school year first', 'Préparez d’abord une année scolaire'),
            action: FilledButton(
              onPressed: () => context.nav.open('/configuration/academic'),
              child: Text(t('School years', 'Années scolaires')),
            ),
          ),
        );
      }
      return Reads<List<Json>>(
        key: ValueKey(year.id),
        topics: const ['grid'],
        load: () async => [
          for (final row in await work.client.periodDefinitions.listAll({
            'schoolId': work.schoolId,
          }))
            if (row['academicYearId'] == year.id) row,
        ],
        waiting: Workbench(
          title: t('Weekly grid', 'Grille horaire'),
          above: const SetupTrail(),
          body: const LoadingState(),
        ),
        builder: (context, slots) {
          final open = slots.where((s) => s.id == bench.subject).firstOrNull;
          return Workbench(
            title: t('Weekly grid', 'Grille horaire'),
            description: t(
              'The hours lessons are placed on. Click an empty time to add one, drag to move.',
              'Les heures sur lesquelles se placent les cours. Cliquez sur un horaire vide pour ajouter, glissez pour déplacer.',
            ),
            above: const SetupTrail(),
            actions: [
              if (edits) ...[
                OutlinedButton(
                  onPressed: () => bench.act('fill'),
                  child: Text(t('Fill the week', 'Remplir la semaine')),
                ),
                FilledButton.icon(
                  onPressed: () => bench.act('slot'),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(t('Add a time', 'Ajouter un créneau')),
                ),
              ],
            ],
            filters: [
              ChoiceFilter<String>(
                label: t('School year', 'Année scolaire'),
                value: year.id,
                options: {for (final y in all) y.id: y.s('name')},
                onChanged: (value) => bench.setFilter({'year': value}),
              ),
              Text(switch (slots.where((s) => s['isTeachingSlot'] == true).length) {
                0 => t('No lesson time yet', 'Aucun créneau de cours'),
                final n => t('$n lesson times a week', '$n créneaux de cours par semaine'),
              }, style: context.type.bodySmall),
            ],
            body: slots.isEmpty
                ? EmptyState(
                    icon: Icons.view_timeline_outlined,
                    title: t('The week is empty', 'La semaine est vide'),
                    detail: t(
                      'Start from a usual school day, then adjust it.',
                      'Partez d’une journée type, puis ajustez-la.',
                    ),
                    action: !edits
                        ? null
                        : FilledButton(
                            onPressed: () => bench.act('fill'),
                            child: Text(t('Fill the week', 'Remplir la semaine')),
                          ),
                  )
                : WeekBoard(
                    monday: _monday,
                    dated: false,
                    selectedId: open?.id,
                    items: [
                      for (final slot in slots)
                        BoardItem(
                          id: slot.id,
                          day: addDays(_monday, weekdayKeys.indexOf(slot.s('dayOfWeek'))),
                          start: minutesOf(slot.s('startTime')) ?? 0,
                          end: minutesOf(slot.s('endTime')) ?? 0,
                          title: slotName(slot.s('name'), t),
                          tone: slot.on('isBreak')
                              ? Tone.neutral
                              : slot.on('isTeachingSlot')
                              ? Tone.primary
                              : Tone.warn,
                          movable: edits,
                        ),
                    ],
                    onOpen: (item) => bench.act('slot', on: item.id),
                    onAdd: !edits
                        ? null
                        : (day, minute) => bench.act(
                            'slot',
                            on: 'new-${weekdayKeys[day.weekday - 1]}-${(minute / 5).round() * 5}',
                          ),
                    onMove: !edits
                        ? null
                        : (item, day, minute) => _move(context, slots, item, day, minute),
                  ),
            panelWidth: bench.action == 'fill' ? 520 : 440,
            onClosePanel: bench.endAction,
            panel: switch (bench.action) {
              'slot' when open != null || edits => _slotForm(
                context,
                bench,
                year,
                slots,
                open,
                edits,
              ),
              'fill' when edits => _fillForm(context, bench, year, slots),
              _ => null,
            },
          );
        },
      );
    },
  );

  static Json? _clash(List<Json> slots, String day, int start, int end, [String? except]) => slots
      .where(
        (s) =>
            s.id != except &&
            s['dayOfWeek'] == day &&
            minutesOf(s.s('startTime'))! < end &&
            minutesOf(s.s('endTime'))! > start,
      )
      .firstOrNull;

  Future<void> _move(
    BuildContext context,
    List<Json> slots,
    BoardItem item,
    DateTime day,
    int minute,
  ) async {
    final t = context.t;
    final session = context.session;
    final slot = slots.firstWhere((s) => s.id == item.id);
    final start = (minute / 5).round() * 5;
    final end = start + (item.end! - item.start);
    final key = weekdayKeys[day.weekday - 1];
    if (start == item.start && key == slot['dayOfWeek']) return;
    await runNow(context, () async {
      final other = _clash(slots, key, start, end, slot.id);
      if (other != null || end >= 1440) {
        throw Refusal(
          other == null
              ? t('This goes past the end of the day.', 'Cela dépasse la fin de la journée.')
              : t(
                  'This overlaps ${slotName(other.s('name'), t)}.',
                  'Cela chevauche ${slotName(other.s('name'), t)}.',
                ),
        );
      }
      await session.run('configure-period-definition', {
        for (final part in const [
          'id',
          'academicYearId',
          'name',
          'shortName',
          'order',
          'isBreak',
          'isTeachingSlot',
        ])
          if (slot[part] != null) part: slot[part],
        'dayOfWeek': key,
        'startTime': clockText(start),
        'endTime': clockText(end),
      }, touches: _touches);
    }, done: t('Moved.', 'Déplacé.'));
  }

  Widget _slotForm(
    BuildContext context,
    Bench bench,
    Json year,
    List<Json> slots,
    Json? slot,
    bool edits,
  ) {
    final t = context.t;
    final session = context.session;
    final seed = slot == null && (bench.subject ?? '').startsWith('new-')
        ? bench.subject!.split('-')
        : null;
    final day = slot?.s('dayOfWeek') ?? seed?[1] ?? 'monday';
    final start = minutesOf(slot?.s('startTime') ?? '') ?? int.tryParse(seed?[2] ?? '') ?? 480;
    final end = minutesOf(slot?.s('endTime') ?? '') ?? (start + 45).clamp(0, 1439);
    final use = slot == null || slot.on('isTeachingSlot')
        ? 'lesson'
        : slot.on('isBreak')
        ? 'break'
        : 'other';
    final uses = {
      'lesson': t('Lessons', 'Cours'),
      'break': t('Break', 'Pause'),
      'other': t('Neither', 'Ni l’un ni l’autre'),
    };
    if (!edits) {
      return Inspector(
        title: slotName(slot!.s('name'), t),
        onClose: bench.endAction,
        child: Facts([
          (t('Day', 'Jour'), weekdayName(day, t)),
          (t('Hours', 'Horaires'), '${clockText(start)} – ${clockText(end)}'),
          (t('Used for', 'Utilisé pour'), uses[use]!),
        ]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FormPanel.on(
            bench,
            key: ValueKey(bench.subject),
            title: slot == null ? t('New time', 'Nouveau créneau') : slotName(slot.s('name'), t),
            submit: slot == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
            done: t('Saved.', 'Enregistré.'),
            allowUnchanged: slot == null,
            items: [
              ChoiceItem('use', t('Used for', 'Utilisé pour'), initial: use, options: uses),
              TextItem(
                'name',
                t('Name', 'Nom'),
                initial: slot == null ? '' : slotName(slot.s('name'), t),
                max: 100,
                hint: t('Period 1', 'Période 1'),
              ),
              TextItem(
                'shortName',
                t('Short name', 'Nom court'),
                initial: slot?.s('shortName') ?? '',
                required: false,
                max: 32,
              ),
              ChoiceItem(
                'day',
                t('Day', 'Jour'),
                initial: day,
                options: {for (final key in weekdayKeys) key: weekdayName(key, t)},
              ),
              PairItem(
                TimeItem('start', t('From', 'De'), initial: clockText(start)),
                TimeItem('end', t('To', 'À'), initial: clockText(end)),
              ),
              TextItem(
                'order',
                t('Position in the day', 'Position dans la journée'),
                initial:
                    '${slot?.i('order') ?? slots.where((s) => s['dayOfWeek'] == day).length + 1}',
                kind: TextInputType.number,
                check: (text) => (int.tryParse(text.trim()) ?? 0) > 0
                    ? null
                    : t(
                        'Enter a whole number above zero.',
                        'Saisissez un nombre entier supérieur à zéro.',
                      ),
              ),
            ],
            onSubmit: (values) {
              final a = minutesOf(values.s('start'))!, b = minutesOf(values.s('end'))!;
              if (a >= b) {
                throw Refusal(
                  t('The end must come after the start.', 'La fin doit venir après le début.'),
                );
              }
              final other = a == start && b == end && values['day'] == day && slot != null
                  ? null
                  : _clash(slots, values.s('day'), a, b, slot?.id);
              if (other != null) {
                throw Refusal(
                  t(
                    'This overlaps ${slotName(other.s('name'), t)}.',
                    'Cela chevauche ${slotName(other.s('name'), t)}.',
                  ),
                );
              }
              return session.run('configure-period-definition', {
                'id': slot?.id ?? values.s(PanelForm.identity),
                'academicYearId': year.id,
                'name': slotName(values.s('name'), (_, fr) => fr),
                'shortName': values.opt('shortName') ?? shorten(values.s('name')),
                'dayOfWeek': values['day'],
                'order': values.i('order'),
                'startTime': values['start'],
                'endTime': values['end'],
                'isBreak': values['use'] == 'break',
                'isTeachingSlot': values['use'] == 'lesson',
              }, touches: _touches);
            },
          ),
        ),
        if (slot != null)
          DeleteBar(
            name: slotName(slot.s('name'), t),
            detail: t(
              'Lessons already planned at this time stay where they are.',
              'Les cours déjà prévus à cet horaire restent en place.',
            ),
            onDelete: () async {
              await context.work.client.periodDefinitions.delete(id: slot.id);
              session.touch(_touches);
            },
            onGone: bench.endAction,
          ),
      ],
    );
  }

  Widget _fillForm(BuildContext context, Bench bench, Json year, List<Json> slots) {
    final t = context.t;
    final session = context.session;
    List<_Row> rows(FormValues v) =>
        v['pattern'] is List<_Row> ? v['pattern'] as List<_Row> : _day();
    List<Json> plan(FormValues v) {
      final days = {...(v['days'] as List? ?? const []).cast<String>()};
      final half = {...(v['half'] as List? ?? const []).cast<String>()};
      return [
        for (final day in weekdayKeys)
          if (days.contains(day))
            for (final (i, row) in rows(v).indexed)
              if (!half.contains(day) || row.start < 720)
                {
                  'dayOfWeek': day,
                  'order': i + 1,
                  'name': slotName(row.label, (_, fr) => fr),
                  'startTime': clockText(row.start),
                  'endTime': clockText(row.end),
                  'isBreak': row.rest,
                  'isTeachingSlot': !row.rest,
                },
      ];
    }

    Iterable<Json> free(FormValues v) => plan(v).where(
      (p) =>
          _clash(
            slots,
            p.s('dayOfWeek'),
            minutesOf(p.s('startTime'))!,
            minutesOf(p.s('endTime'))!,
          ) ==
          null,
    );
    final names = {for (final key in weekdayKeys) key: weekdayName(key, t)};
    Widget days(Object? value, ValueChanged<Object?> onChanged) {
      final held = {...(value as List? ?? const []).cast<String>()};
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final e in names.entries)
            FilterChip(
              label: Text(e.value),
              selected: held.contains(e.key),
              onSelected: (on) => onChanged([
                for (final key in weekdayKeys)
                  if (key == e.key ? on : held.contains(key)) key,
              ]),
            ),
        ],
      );
    }

    return FormPanel.on(
      bench,
      title: t('Fill the week', 'Remplir la semaine'),
      subtitle: Text(year.s('name')),
      submit: t('Add these times', 'Ajouter ces créneaux'),
      done: t('Week filled.', 'Semaine remplie.'),
      items: [
        CustomItem(
          'days',
          t('School days', 'Jours de classe'),
          initial: weekdayKeys.take(5).toList(),
          check: (value) => (value as List? ?? const []).isEmpty
              ? t('Choose at least one day.', 'Choisissez au moins un jour.')
              : null,
          builder: (context, value, onChanged, _) => days(value, onChanged),
        ),
        CustomItem(
          'half',
          t('Mornings only on', 'Matin seulement le'),
          initial: const <String>[],
          builder: (context, value, onChanged, _) => days(value, onChanged),
        ),
        CustomItem(
          'pattern',
          t('A school day', 'Une journée type'),
          initial: _day(),
          check: (value) {
            final rows = value! as List<_Row>;
            if (rows.isEmpty) return t('Add at least one time.', 'Ajoutez au moins un créneau.');
            for (final (i, row) in rows.indexed) {
              if (row.label.trim().isEmpty) {
                return t('Name every time.', 'Nommez chaque créneau.');
              }
              if (row.start >= row.end ||
                  rows.skip(i + 1).any((o) => row.start < o.end && row.end > o.start)) {
                return t(
                  '${row.label}: check the hours, two times overlap or end before they start.',
                  '${row.label} : vérifiez les heures, deux créneaux se chevauchent ou finissent avant de commencer.',
                );
              }
            }
            return null;
          },
          builder: (context, value, onChanged, _) => _Pattern(value! as List<_Row>, onChanged),
        ),
        ViewItem((context, v) {
          final all = plan(v).length, left = free(v).length;
          return Notice(
            left == all
                ? all == 1
                      ? t('1 time will be added.', '1 créneau sera ajouté.')
                      : t('$all times will be added.', '$all créneaux seront ajoutés.')
                : t(
                    '$left times will be added. ${all - left} overlap what is already there and are left out.',
                    '$left créneaux seront ajoutés. ${all - left} chevauchent l’existant et sont ignorés.',
                  ),
            tone: left == 0 ? Tone.warn : Tone.info,
            live: true,
          );
        }),
      ],
      onSubmit: (values) async {
        final form = values.s(PanelForm.identity);
        final wanted = free(values).toList();
        if (wanted.isEmpty) {
          throw Refusal(
            t(
              'Nothing to add: the week is already full.',
              'Rien à ajouter : la semaine est déjà remplie.',
            ),
          );
        }
        var saved = 0;
        try {
          for (final slot in wanted) {
            final key = '$form-${slot['dayOfWeek']}-${slot['startTime']}-${slot['endTime']}';
            await session.once(key, () async {
              await session.run('configure-period-definition', {
                'id': session.idFor(key),
                'academicYearId': year.id,
                'shortName': shorten(slot.s('name')),
                ...slot,
              });
            });
            saved++;
          }
        } catch (error) {
          throw Refusal(
            t(
              '$saved of ${wanted.length} times were added. ${describeError(error, t)} Send again to finish.',
              '$saved créneaux sur ${wanted.length} ajoutés. ${describeError(error, t)} Envoyez à nouveau pour terminer.',
            ),
          );
        } finally {
          if (saved == wanted.length) session.touch(_touches);
        }
      },
    );
  }
}

/// The rows of a usual day, edited in place.
class _Pattern extends StatelessWidget {
  const _Pattern(this.rows, this.onChanged);
  final List<_Row> rows;
  final ValueChanged<Object?> onChanged;

  void _set(int i, _Row row) =>
      onChanged([for (final (j, other) in rows.indexed) j == i ? row : other]);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Gap.sm,
          children: [
            TextButton(
              onPressed: () => onChanged(_day()),
              child: Text(t('Full day', 'Journée entière')),
            ),
            TextButton(
              onPressed: () => onChanged(_day(morning: true)),
              child: Text(t('Mornings', 'Matinées')),
            ),
            TextButton(
              onPressed: () =>
                  onChanged(<_Row>[(label: 'Période 1', start: 480, end: 525, rest: false)]),
              child: Text(t('Start from one', 'Partir d’un seul')),
            ),
          ],
        ),
        for (final (i, row) in rows.indexed)
          Padding(
            key: ValueKey((rows.length, i)),
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: slotName(row.label, t),
                    onChanged: (text) =>
                        _set(i, (label: text, start: row.start, end: row.end, rest: row.rest)),
                    decoration: InputDecoration(isDense: true, labelText: t('Name', 'Nom')),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 92,
                  child: TimeField(
                    value: clockText(row.start),
                    onChanged: (text) => _set(i, (
                      label: row.label,
                      start: minutesOf(text) ?? row.start,
                      end: row.end,
                      rest: row.rest,
                    )),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 92,
                  child: TimeField(
                    value: clockText(row.end),
                    onChanged: (text) => _set(i, (
                      label: row.label,
                      start: row.start,
                      end: minutesOf(text) ?? row.end,
                      rest: row.rest,
                    )),
                  ),
                ),
                IconButton(
                  tooltip: row.rest ? t('Break', 'Pause') : t('Lesson', 'Cours'),
                  isSelected: row.rest,
                  onPressed: () =>
                      _set(i, (label: row.label, start: row.start, end: row.end, rest: !row.rest)),
                  icon: const Icon(Icons.school_outlined, size: 18),
                  selectedIcon: const Icon(Icons.free_breakfast_outlined, size: 18),
                ),
                IconButton(
                  tooltip: t('Remove', 'Retirer'),
                  onPressed: () => onChanged([
                    for (final (j, other) in rows.indexed)
                      if (j != i) other,
                  ]),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () {
              final at = (rows.lastOrNull?.end ?? 480).clamp(0, 1390);
              final lessons = rows.where((r) => !r.rest).length;
              onChanged([
                ...rows,
                (label: 'Période ${lessons + 1}', start: at, end: at + 45, rest: false),
              ]);
            },
            icon: const Icon(Icons.add, size: 17),
            label: Text(t('Add a time', 'Ajouter un créneau')),
          ),
        ),
      ],
    );
  }
}
