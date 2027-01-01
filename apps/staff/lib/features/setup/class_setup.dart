import 'dart:async';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../app/places.dart';
import '../../core/book.dart' show natural;
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/permission_names.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../teachers/assignments.dart';
import 'reference_lists.dart' show holds, shorten;

const _touches = ['classes', 'levels', 'teacher-assignments'];
const _access = ['class-access', 'rights'];

/// "6ème C" after A and B, "6ème 3" after 1 and 2.
String nextClassName(String level, Iterable<String> taken) {
  final label = level.trim();
  final names = {for (final name in taken) name.trim()};
  final tails = [
    for (final name in names)
      if (name.startsWith(label) && name.length > label.length) name.substring(label.length).trim(),
  ];
  final letters = tails.isNotEmpty && tails.every(RegExp(r'^[a-zA-Z]$').hasMatch);
  for (var i = 0; ; i++) {
    final name = '$label ${letters && i < 10 ? 'ABCDEFGHIJ'[i] : i + 1}';
    if (!names.contains(name)) return name;
  }
}

/// Classes as the school sets them up. What happens in them is under Classes.
class ClassSetupPage extends StatelessWidget {
  const ClassSetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final configures = holds(work, 'SCHOOL_CONFIGURE') && work.yearId != null;
    final modes = {
      'session': t('Every lesson', 'À chaque cours'),
      'daily': t('Once a day', 'Une fois par jour'),
    };
    return ListBench(
      base: '/configuration/structure/classes',
      byPath: true,
      title: t('Classes', 'Classes'),
      panelWidth: 520,
      topics: const [..._touches, 'students'],
      search: t('Class or level', 'Classe ou niveau'),
      load: (query) async {
        final book = context.book;
        final (classes, levels) = await (book.classes(), book.levels()).wait;
        return ListPage.all(
          [...classes],
          query,
          search: (row) => [row['name'], row['shortName'], row['gradeName']],
          where: (row) => query['level'] == null || row['gradeLevelId'] == query['level'],
          extra: levels,
        );
      },
      labelOf: (row) => row.s('name'),
      groupOf: (row) => row.opt('gradeName') ?? '—',
      emptyTitle: t('No class yet this year', 'Aucune classe pour cette année'),
      emptyIcon: Icons.meeting_room_outlined,
      actions: (context, bench, page) => [
        if (configures && ((page?.extra as List<Json>?)?.isNotEmpty ?? false))
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New class', 'Nouvelle classe')),
          ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Level', 'Niveau'),
          value: bench.filterOrNull('level'),
          options: {
            for (final level in (bench.page().lastValue?.extra as List<Json>?) ?? const <Json>[])
              level.id: level.s('name'),
          },
          onChanged: (value) => bench.setFilter({'level': value}),
        ),
      ],
      columns: [
        Col(
          label: t('Class', 'Classe'),
          flex: 3,
          cell: (_, row) =>
              TwoLine(row.s('name'), row['shortName'] == row['name'] ? null : row.opt('shortName')),
        ),
        Col(
          label: t('Students', 'Élèves'),
          width: 110,
          end: true,
          cell: (context, row) {
            final held = row.i('students'), room = row.n('capacity');
            return Text(
              room == null ? '$held' : t('$held of $room', '$held sur $room'),
              style: room != null && held > room
                  ? context.type.titleSmall!.copyWith(color: context.ed.danger)
                  : null,
            );
          },
        ),
        Col(
          label: t('Attendance is taken', 'L’appel se fait'),
          width: 150,
          from: 520,
          cell: (_, row) => Cell(modes[row['attendanceMode']] ?? modes['session']!),
        ),
      ],
      csvName: 'class-groups',
      csv: [
        (t('Class', 'Classe'), (r) => r['name']),
        (t('Level', 'Niveau'), (r) => r['gradeName']),
        (t('Students', 'Élèves'), (r) => r['students']),
        (t('Capacity', 'Capacité'), (r) => r['capacity']),
        (t('Attendance', 'Appel'), (r) => modes[r['attendanceMode']] ?? modes['session']),
      ],
      panel: (context, bench, id, row) {
        final levels = (bench.page().lastValue?.extra as List<Json>?) ?? const [];
        if (id == null) {
          return bench.action == 'new' && configures
              ? _ClassForm(bench, null, levels, modes)
              : null;
        }
        if (row == null) return MissingRecord(bench);
        return switch (bench.action) {
              'edit' when configures => _ClassForm(bench, row, levels, modes),
              'access' => _AccessForm(bench, row),
              _ => null,
            } ??
            _Class(bench, row, modes, configures);
      },
    );
  }
}

/// Class teachers in place now, and who can be chosen. Empty without the
/// right to know.
Future<({List<Json> held, List<Json> people})?> _teachers(Workspace work, String id) async {
  try {
    final (held, people) = await (
      work.client.teacherAssignments.listAll({
        'classGroupId': id,
        'academicYearId': work.yearId,
        'kind': 'homeroom',
        'status': 'active',
      }),
      work.client.teachers.listAll({'schoolId': work.schoolId}),
    ).wait;
    people.sort((a, b) => natural(personName(a), personName(b)));
    return (held: held, people: people);
  } catch (error) {
    if (forbidden(error)) return null;
    rethrow;
  }
}

Future<List<Json>> _staff(Workspace work) async {
  try {
    final rows = await work.client.staffMembers.listAll({
      'schoolId': work.schoolId,
      'accountKind': 'human',
    });
    return rows..sort((a, b) => natural(personName(a), personName(b)));
  } catch (error) {
    if (forbidden(error)) return [];
    rethrow;
  }
}

bool _now(Json row) {
  final now = clock();
  final from = DateTime.tryParse(row.s('startsAt')), until = DateTime.tryParse(row.s('endsAt'));
  return (from == null || !now.isBefore(from)) && (until == null || now.isBefore(until));
}

class _Class extends StatelessWidget {
  const _Class(this.bench, this.row, this.modes, this.configures);
  final Bench bench;
  final Json row;
  final Map<String, String> modes;
  final bool configures;

  Future<void> _delete(BuildContext context) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Delete “${row.s('name')}”?', 'Supprimer « ${row.s('name')} » ?'),
      detail: t(
        'Only a class that was never used can be deleted. The subjects it got from its level go with it. This cannot be undone.',
        'Seule une classe jamais utilisée peut être supprimée. Les matières reçues de son niveau partent avec elle. C’est définitif.',
      ),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final session = context.session;
    final gone = await runNow(
      context,
      () => session.run('remove-class-group', {
        'classGroupId': row.id,
        'withSubjects': true,
      }, touches: _touches),
      done: t('Class deleted.', 'Classe supprimée.'),
    );
    if (gone) bench.close();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return Inspector(
      cards: true,
      title: row.s('name'),
      subtitle: Text(row.s('gradeName')),
      onClose: bench.close,
      actions: [
        if (configures)
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),
        // The server also refuses a class that has any record.
        if (configures && row.i('students') == 0)
          TextButton(onPressed: () => _delete(context), child: Text(t('Delete', 'Supprimer'))),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('Details', 'Détails'),
            children: [
              Reads<(List<Json>, ({List<Json> held, List<Json> people})?)>(
                key: ValueKey(row.id),
                topics: _touches,
                load: () => (_staff(work), _teachers(work, row.id)).wait,
                builder: (context, data) {
                  final (staff, teachers) = data;
                  final lead = staff.where((s) => s.id == row['homeroomStaffId']).firstOrNull;
                  final names = [
                    for (final a in teachers?.held ?? const <Json>[])
                      if (_now(a))
                        ?(teachers!.people.where((p) => p.id == a['teacherId']).map(personName))
                            .firstOrNull,
                  ];
                  return Facts([
                    (
                      t('Students', 'Élèves'),
                      row.n('capacity') == null
                          ? '${row.i('students')}'
                          : t(
                              '${row.i('students')}, for ${row.i('capacity')} places',
                              '${row.i('students')}, pour ${row.i('capacity')} places',
                            ),
                    ),
                    (
                      t('Attendance is taken', 'L’appel se fait'),
                      modes[row['attendanceMode']] ?? modes['session']!,
                    ),
                    (
                      t('Class teacher', 'Professeur principal'),
                      teachers == null
                          ? t('You cannot see this', 'Vous ne pouvez pas voir ceci')
                          : names.isEmpty
                          ? t('Nobody', 'Personne')
                          : names.join(', '),
                    ),
                    (
                      t('Coordinator', 'Responsable'),
                      lead == null
                          ? row.opt('homeroomStaffId') == null
                                ? t('Nobody', 'Personne')
                                : t('Name not available', 'Nom indisponible')
                          : personName(lead),
                    ),
                  ]);
                },
              ),
            ],
          ),
          SectionCard(
            t('Extra access to this class', 'Accès particuliers à cette classe'),
            trailing: holds(work, 'STAFF_MANAGE') && holds(work, 'ACCESS_CONTROL_MANAGE')
                ? TextButton(
                    onPressed: () => bench.act('access'),
                    child: Text(t('Give access', 'Donner un accès')),
                  )
                : null,
            children: [_AccessList(bench, row)],
          ),
          SectionCard(
            t('This class day to day', 'Cette classe au quotidien'),
            children: [
              Ruled(gap: 0, [
                for (final tab in ClassTab.values)
                  if (tab.opens(context.can))
                    PanelLink(
                      icon: tab.icon,
                      label: t(tab.label.$1, tab.label.$2),
                      onTap: () => context.nav.open('/classes/${row.id}/${tab.path}'),
                    ),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// Rights given for this class only, on top of what a person already has.
class _AccessList extends StatelessWidget {
  const _AccessList(this.bench, this.row);
  final Bench bench;
  final Json row;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    return Reads<(List<Json>, List<Json>)>(
      key: ValueKey(row.id),
      topics: _access,
      load: () => (_records(work, row.id), _staff(work)).wait,
      builder: (context, data) {
        final t = context.t;
        final (records, staff) = data;
        final all = holds(work, 'ACCESS_CONTROL_READ');
        final manages = holds(work, 'STAFF_MANAGE') && holds(work, 'ACCESS_CONTROL_MANAGE');
        if (records.isEmpty) {
          return Text(
            all
                ? t('Nobody has extra access.', 'Personne n’a d’accès particulier.')
                : t(
                    'You can only see your own access here, and you have none.',
                    'Vous ne voyez ici que vos propres accès, et vous n’en avez aucun.',
                  ),
            style: context.type.bodySmall,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Ruled(gap: 2, [
              for (final record in records)
                Row(
                  children: [
                    Expanded(
                      child: TwoLine(
                        switch (staff.where((s) => s.id == record['staffId']).firstOrNull) {
                          final person? => personName(person),
                          _ => t('Name not available', 'Nom indisponible'),
                        },
                        [
                          record.s('responsibility'),
                          for (final p in (record['permissions'] as List? ?? const []))
                            permissionName('$p', t),
                        ].join(' · '),
                      ),
                    ),
                    if (manages && (all || record['staffId'] == work.member.actor)) ...[
                      IconButton(
                        tooltip: t('Edit', 'Modifier'),
                        iconSize: 18,
                        onPressed: () => bench.act('access', on: record.id),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: t('Take back', 'Retirer'),
                        iconSize: 18,
                        onPressed: () => _remove(context, record),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ],
                ),
            ]),
          ],
        );
      },
    );
  }

  static Future<List<Json>> _records(Workspace work, String id) async {
    final rows = await work.client.staffAssignments.listAll({
      'classGroupId': id,
      'academicYearId': work.yearId,
    });
    return [
      for (final r in rows)
        // Access to one subject, lesson or assessment is managed elsewhere.
        if (r['classSubjectId'] == null &&
            r['assessmentId'] == null &&
            r['lessonSessionId'] == null &&
            (holds(work, 'ACCESS_CONTROL_READ') || r['staffId'] == work.member.actor))
          r,
    ];
  }

  Future<void> _remove(BuildContext context, Json record) async {
    final t = context.t;
    final session = context.session;
    final work = context.work;
    final self = record['staffId'] == work.member.actor;
    final sure = await confirm(
      context,
      title: t('Take this access back?', 'Retirer cet accès ?'),
      detail: self
          ? t('This is your own access.', 'Il s’agit de votre propre accès.')
          : t(
              'Other rights this person has are not affected.',
              'Les autres droits de cette personne ne changent pas.',
            ),
      action: t('Take back', 'Retirer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(
      context,
      () => session.run('remove-staff-assignment', {
        'staffAssignmentId': record.id,
      }, touches: _access),
      done: t('Access taken back.', 'Accès retiré.'),
    );
    if (gone && self) await session.restore(selected: work.member, yearId: work.yearId);
  }
}

class _ClassForm extends StatelessWidget {
  const _ClassForm(this.bench, this.row, this.levels, this.modes);
  final Bench bench;
  final Json? row;
  final List<Json> levels;
  final Map<String, String> modes;

  @override
  Widget build(
    BuildContext context,
  ) => FormRead<(List<Json>, ({List<Json> held, List<Json> people})?, List<Json>)>(
    bench,
    load: () {
      final work = context.work;
      final book = context.book;
      return (
        _staff(work),
        row == null || !holds(work, 'STAFF_MANAGE')
            ? Future<({List<Json> held, List<Json> people})?>.value()
            : _teachers(work, row!.id),
        book.classes(),
      ).wait;
    },
    builder: (context, data) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      final (staff, teachers, classes) = data;
      final held = teachers?.held ?? const <Json>[];
      final level =
          levels.where((l) => l.id == bench.filterOrNull('level')).firstOrNull ??
          levels.firstOrNull;
      String propose(Json? level) => level == null
          ? ''
          : nextClassName(level.opt('shortName') ?? level.s('name'), [
              for (final c in classes)
                if (c['gradeLevelId'] == level.id) c.s('name'),
            ]);
      return FormPanel.on(
        bench,
        title: row?.s('name') ?? t('New class', 'Nouvelle classe'),
        subtitle: row == null ? null : Text(row!.s('gradeName')),
        submit: row == null ? t('Create', 'Créer') : t('Save', 'Enregistrer'),
        done: t('Class saved.', 'Classe enregistrée.'),
        allowUnchanged: row == null,
        items: [
          if (row == null)
            PickItem.of(
              'level',
              t('Level', 'Niveau'),
              initial: level?.id ?? '',
              options: [for (final l in levels) Pick(l.id, l.s('name'), l.opt('cycle'))],
            ),
          TextItem('name', t('Name', 'Nom'), initial: row?.s('name') ?? propose(level), max: 100),
          TextItem(
            'shortName',
            t('Short name', 'Nom court'),
            initial: row?.s('shortName') ?? '',
            required: false,
            max: 32,
          ),
          TextItem(
            'capacity',
            t('Places', 'Places'),
            initial: row?.s('capacity') ?? '',
            required: false,
            kind: TextInputType.number,
            check: (text) => text.trim().isEmpty || (int.tryParse(text.trim()) ?? 0) > 0
                ? null
                : t(
                    'Enter a whole number above zero.',
                    'Saisissez un nombre entier supérieur à zéro.',
                  ),
          ),
          ChoiceItem(
            'mode',
            t('Attendance is taken', 'L’appel se fait'),
            initial: row?.opt('attendanceMode') ?? 'session',
            options: modes,
          ),
          if (staff.isNotEmpty)
            PickItem.of(
              'lead',
              t('Coordinator', 'Responsable'),
              initial: row?.s('homeroomStaffId') ?? '',
              required: false,
              options: [
                for (final s in staff)
                  if (s['isActive'] == true || s.id == row?['homeroomStaffId'])
                    Pick(s.id, personName(s)),
              ],
            ),
          if (teachers != null)
            PickItem.of(
              'teacher',
              t('Class teacher', 'Professeur principal'),
              initial: held.firstOrNull?.s('teacherId') ?? '',
              required: false,
              options: [
                for (final p in teachers.people)
                  if (p['isActive'] != false || held.any((a) => a['teacherId'] == p.id))
                    Pick(p.id, personName(p)),
              ],
              help: held.length > 1
                  ? t(
                      'This class has ${held.length} class teachers. Choosing another one replaces them all.',
                      'Cette classe a ${held.length} professeurs principaux. En choisir un autre les remplace tous.',
                    )
                  : null,
            ),
        ],
        onSubmit: (values) async {
          final form = values.s(PanelForm.identity);
          final id = row?.id ?? form;
          final details = {
            'name': values.s('name'),
            'shortName': values.opt('shortName') ?? shorten(values.s('name')),
            'capacity': values.n('capacity'),
            'attendanceMode': values['mode'],
            'homeroomStaffId': staff.isEmpty ? row?.opt('homeroomStaffId') : values.opt('lead'),
          };
          if (row == null) {
            await session.run(
              'create-class-group',
              {
                'id': id,
                'schoolId': work.schoolId,
                'academicYearId': work.yearId,
                'gradeLevelId': values.s('level'),
                ...details,
              },
              touches: const [..._touches, 'subjects', 'teaching'],
            );
            bench.opensNext(id);
            return;
          }
          await session.run('update-class-group-configuration', {'classGroupId': id, ...details});
          final teacher = values.opt('teacher');
          if (teachers != null && teacher != held.firstOrNull?.opt('teacherId')) {
            for (final a in held) {
              if (a['teacherId'] == teacher) continue;
              await session.once(
                'homeroom-off-${a.id}',
                () => session.run('remove-teacher-assignment', {'teacherAssignmentId': a.id}),
              );
            }
            if (teacher != null && !held.any((a) => a['teacherId'] == teacher)) {
              await session.run('assign-teacher', {
                'id': session.idFor('homeroom-$form-$teacher'),
                'teacherId': teacher,
                'academicYearId': work.yearId,
                'kind': 'homeroom',
                'classGroupId': id,
                'classSubjectId': null,
                'responsibility': null,
                'startsAt': null,
                'endsAt': null,
                'status': 'active',
              });
            }
          }
          session.touch({..._touches, ...assignmentTouches});
        },
      );
    },
  );
}

class _AccessForm extends StatelessWidget {
  const _AccessForm(this.bench, this.row);
  final Bench bench;
  final Json row;

  @override
  Widget build(BuildContext context) => FormRead<(List<Json>, List<Json>, Json)>(
    bench,
    load: () {
      final work = context.work;
      return (
        _AccessList._records(work, row.id),
        _staff(work),
        work.client.requestRoute<Json>('GET', '/core/authorization/permission-catalog'),
      ).wait;
    },
    builder: (context, data) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      final (records, staff, catalog) = data;
      final record = records.where((r) => r.id == bench.subject).firstOrNull;
      if (record == null && bench.subject != null) return MissingRecord(bench);
      final rights = {
        for (final p in catalog.list('items'))
          if (p.on('staffAssignable') &&
              (p['assignmentTargets'] as List? ?? const []).contains('class_group'))
            p.s('permission'): permissionName(p.s('permission'), t),
      };
      return FormPanel.on(
        bench,
        title: record == null
            ? t('Give access to ${row.s('name')}', 'Donner accès à ${row.s('name')}')
            : t('Change this access', 'Modifier cet accès'),
        submit: record == null ? t('Give access', 'Donner l’accès') : t('Save', 'Enregistrer'),
        done: t('Access saved.', 'Accès enregistré.'),
        allowUnchanged: record == null,
        items: [
          PickItem.of(
            'staff',
            t('Person', 'Personne'),
            initial: record?.s('staffId') ?? '',
            options: [
              for (final s in staff)
                if (s['isActive'] == true || s.id == record?['staffId']) Pick(s.id, personName(s)),
            ],
          ),
          TextItem(
            'role',
            t('In what role', 'À quel titre'),
            initial: record?.s('responsibility') ?? '',
            max: 200,
            hint: t('Year supervisor, replacement…', 'Éducateur de niveau, remplacement…'),
          ),
          CustomItem(
            'rights',
            t('What they may do in this class', 'Ce qu’elle peut faire dans cette classe'),
            initial: [
              for (final p in (record?['permissions'] as List? ?? const []))
                if (rights.containsKey(p)) '$p',
            ],
            builder: (context, value, onChanged, _) => Checklist(
              options: rights,
              value: {...(value! as List).cast<String>()},
              groupOf: (code) => permissionGroupName(permissionGroup(code), t),
              onChanged: (next) => onChanged([...next]),
            ),
          ),
        ],
        onSubmit: (values) async {
          final who = values.s('staff');
          await session.run('assign-staff', {
            'id': record?.id ?? values.s(PanelForm.identity),
            'classGroupId': row.id,
            'academicYearId': work.yearId,
            'staffId': who,
            'permissions': values['rights'],
            'responsibility': values.s('role'),
            'classSubjectId': null,
            'assessmentId': null,
            'lessonSessionId': null,
          }, touches: _access);
          if (who == work.member.actor || record?['staffId'] == work.member.actor) {
            await session.restore(selected: work.member, yearId: work.yearId);
          }
        },
      );
    },
  );
}
