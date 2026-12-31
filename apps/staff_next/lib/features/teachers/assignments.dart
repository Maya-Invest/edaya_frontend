import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';

const assignmentTouches = ['assignments', 'subjects', 'timetable', 'teachers', 'classes'];

/// Naming a teacher for a class changes what they can open, so it asks for
/// both rights over the whole school.
bool assignsTeachers(Workspace work) => const [
  'ACCESS_CONTROL_MANAGE',
  'STAFF_MANAGE',
].every((p) => work.scopes(p).whereType<SchoolGrantScope>().isNotEmpty);

/// One subject as a class takes it.
typedef Offer = ({
  String id,
  String classId,
  String className,
  String subjectId,
  String subject,
  bool offered,
});

/// Who teaches what this year.
class AssignmentBook {
  AssignmentBook(this.classes, this.offers, this.rows, this.teachers);

  /// Classes in the order of their grade levels.
  final List<Json> classes;
  final Map<String, Offer> offers;
  final List<Json> rows;
  final Map<String, Json> teachers;

  static Future<AssignmentBook> load(
    BuildContext context, {
    String? teacherId,
    String? classId,
  }) async {
    final work = context.work;
    final book = context.book;
    final api = work.client;
    Future<List<Json>> allowed(Future<List<Json>> read) async {
      try {
        return await read;
      } catch (error) {
        if (forbidden(error)) return const [];
        rethrow;
      }
    }

    final (rows, all, people) = await (
      api.teacherAssignments.listAll({'teacherId': ?teacherId, 'academicYearId': work.yearId}),
      allowed(book.classes()),
      allowed(api.teachers.listAll({'schoolId': work.schoolId})),
    ).wait;
    final classes = [
      for (final row in all)
        if (classId == null || row.id == classId) row,
    ];
    final offers = <String, Offer>{};
    if (classes.isNotEmpty) {
      final (subjects, links) = await (
        allowed(book.subjects()),
        allowed(
          api.classSubjects.listAll({
            'classGroupId': {
              r'$in': [for (final c in classes) c.id],
            },
          }),
        ),
      ).wait;
      final names = namesOf(subjects), groups = namesOf(classes);
      for (final link in links) {
        final name = names[link['subjectId']], group = groups[link['classGroupId']];
        if (name == null || group == null) continue;
        offers[link.id] = (
          id: link.id,
          classId: link.s('classGroupId'),
          className: group,
          subjectId: link.s('subjectId'),
          subject: name,
          offered: link['isOffered'] != false,
        );
      }
    }
    return AssignmentBook(
      classes,
      offers,
      [
        for (final row in rows)
          if (row['academicYearId'] == work.yearId) row,
      ],
      {for (final p in people) p.id: p},
    );
  }

  String classOf(Json row) => offers[row['classSubjectId']]?.classId ?? row.s('classGroupId');
  String className(String id) => classes.where((c) => c.id == id).firstOrNull?.s('name') ?? '';

  /// An assignment that says the same thing over some of the same days.
  bool taken(String teacherId, String target, String? from, String? until, {String? except}) =>
      rows.any(
        (row) =>
            row.id != except &&
            row['status'] == 'active' &&
            row['teacherId'] == teacherId &&
            (row['kind'] == 'homeroom' ? 'class:${row['classGroupId']}' : row['classSubjectId']) ==
                target &&
            (from == null || row.opt('endsAt') == null || row.day('endsAt').compareTo(from) >= 0) &&
            (until == null ||
                row.opt('startsAt') == null ||
                row.day('startsAt').compareTo(until) <= 0),
      );
}

String dutyName(Json row, AssignmentBook book, Lang lang) => row['kind'] == 'homeroom'
    ? lang.t('Class teacher', 'Professeur principal')
    : catalogLabel(
        book.offers[row['classSubjectId']]?.subject ?? lang.t('A subject', 'Une matière'),
        lang.code,
      );

String? assignmentDates(Json row, Lang lang) {
  final from = row.opt('startsAt') == null ? null : lang.date(row.day('startsAt'), utc: true);
  final until = row.opt('endsAt') == null ? null : lang.date(row.day('endsAt'), utc: true);
  return switch ((from, until)) {
    (null, null) => null,
    (final a?, null) => lang.t('from $a', 'dès le $a'),
    (null, final b?) => lang.t('until $b', 'jusqu’au $b'),
    (final a?, final b?) => '$a – $b',
  };
}

/// Gives one teacher several subjects at once, or changes one assignment.
class AssignmentForm extends StatelessWidget {
  const AssignmentForm(
    this.bench,
    this.book, {
    super.key,
    this.row,
    this.teacher,
    this.offer,
    this.homeroomOf,
  });
  final Bench bench;
  final AssignmentBook book;
  final Json? row;
  final Json? teacher;

  /// What the form starts from when it is opened on a gap.
  final String? offer, homeroomOf;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final session = context.session;
    final offers = [
      for (final offer in book.offers.values)
        if (offer.offered || offer.id == row?['classSubjectId'])
          Pick(offer.id, '${offer.className} · ${catalogLabel(offer.subject, lang.code)}'),
    ];
    final people = [
      for (final person in book.teachers.values)
        if (person['isActive'] != false || person.id == row?['teacherId'])
          Pick(person.id, personName(person), person.opt('identifier')),
    ]..sort((a, b) => a.label.compareTo(b.label));
    final start = row?.opt('startsAt') == null ? '' : row!.day('startsAt');
    final end = row?.opt('endsAt') == null ? '' : row!.day('endsAt');
    final given = {
      if (offer case final id?)
        if (offers.where((o) => o.id == id).firstOrNull case final found?) id: found.label,
    };
    bool homeroom(FormValues v) => v['kind'] == 'homeroom';
    return FormPanel.on(
      bench,
      title: row == null
          ? t('Assign a teacher', 'Affecter un enseignant')
          : t('Change the assignment', 'Modifier l’affectation'),
      subtitle: teacher == null ? null : Text(personName(teacher!)),
      submit: row == null ? t('Assign', 'Affecter') : t('Save', 'Enregistrer'),
      done: row == null
          ? t('Teacher assigned.', 'Enseignant affecté.')
          : t('Assignment saved.', 'Affectation enregistrée.'),
      allowUnchanged: row == null,
      items: [
        if (teacher == null)
          PickItem.of(
            'teacher',
            t('Teacher', 'Enseignant'),
            initial: row?.s('teacherId') ?? '',
            options: people,
          ),
        ChoiceItem(
          'kind',
          t('As', 'En tant que'),
          initial: row?.opt('kind') ?? (homeroomOf == null ? 'subject' : 'homeroom'),
          options: {
            'subject': t('Subject teacher', 'Enseignant d’une matière'),
            'homeroom': t('Class teacher', 'Professeur principal'),
          },
        ),
        if (row == null)
          ManyItem(
            'offers',
            t('Classes and subjects', 'Classes et matières'),
            search: searchIn(offers),
            initial: given,
            min: 1,
            when: (v) => !homeroom(v),
          )
        else
          PickItem.of(
            'offer',
            t('Class and subject', 'Classe et matière'),
            initial: row!.s('classSubjectId'),
            options: offers,
            when: (v) => !homeroom(v),
          ),
        PickItem.of(
          'class',
          t('Class', 'Classe'),
          initial: row?.s('classGroupId') ?? homeroomOf ?? '',
          options: [
            for (final group in book.classes)
              Pick(group.id, group.s('name'), group.opt('gradeName')),
          ],
          when: homeroom,
        ),
        PairItem(
          DateItem('from', t('From', 'Du'), initial: start, required: false),
          DateItem('until', t('Until', 'Au'), initial: end, required: false),
        ),
        ViewItem(
          (context, _) => Text(
            t(
              'Leave the dates empty for the whole year.',
              'Laissez les dates vides pour toute l’année.',
            ),
            style: context.type.labelSmall,
          ),
        ),
        TextItem(
          'responsibility',
          t('Note', 'Précision'),
          initial: row?.s('responsibility') ?? '',
          required: false,
          hint: t('Replacement, group A…', 'Remplacement, groupe A…'),
        ),
        if (row != null)
          ToggleItem(
            'ended',
            t('This assignment has ended', 'Cette affectation est terminée'),
            initial: row!['status'] == 'ended',
          ),
      ],
      onSubmit: (values) async {
        final who = teacher?.id ?? values.s('teacher');
        final from = values.opt('from'), until = values.opt('until');
        final ended = values['ended'] == true;
        if (from != null && until != null && from.compareTo(until) > 0) {
          throw Refusal(
            t('The last day comes before the first.', 'Le dernier jour précède le premier.'),
          );
        }
        if (ended && until == null) {
          throw Refusal(t('Give the day it ended.', 'Indiquez le jour où elle s’est terminée.'));
        }
        final class_ = values.opt('class');
        final targets = homeroom(values)
            ? ['class:$class_']
            : row == null
            ? (values['offers'] as Map).keys.cast<String>().toList()
            : [values.s('offer')];
        if (!ended) {
          final twice = [
            for (final target in targets)
              if (book.taken(who, target, from, until, except: row?.id)) target,
          ];
          if (twice.isNotEmpty) {
            final offer = book.offers[twice.first];
            throw Refusal(
              t(
                'Already assigned over these dates: ${offer == null ? t('class teacher', 'professeur principal') : '${offer.className} · ${offer.subject}'}.',
                'Déjà affecté sur ces dates : ${offer == null ? 'professeur principal' : '${offer.className} · ${offer.subject}'}.',
              ),
            );
          }
        }
        // An untouched day keeps the exact moment it was stored with.
        String? instant(String? day, String key, String before) => day == null
            ? null
            : day == before
            ? row!.s(key)
            : '${day}T00:00:00.000Z';
        final form = values.s(PanelForm.identity);
        for (final target in targets) {
          final offer = book.offers[target];
          await session.once('assign-$form-$target', () async {
            await session.run('assign-teacher', {
              'id': row?.id ?? session.idFor('assign-$form-$target'),
              'teacherId': who,
              'academicYearId': work.yearId,
              'classGroupId': offer?.classId ?? class_,
              'kind': values['kind'],
              'classSubjectId': offer?.id,
              'startsAt': instant(from, 'startsAt', start),
              'endsAt': instant(until, 'endsAt', end),
              'responsibility': values.opt('responsibility'),
              'status': ended ? 'ended' : 'active',
            });
          });
        }
        session.touch(assignmentTouches);
      },
    );
  }
}

Future<void> removeAssignment(BuildContext context, Json row, String name) async {
  final t = context.t;
  final sure = await confirm(
    context,
    title: t('Remove this assignment?', 'Supprimer cette affectation ?'),
    detail: t(
      '$name\nThe teacher loses access to this class at once. If they did teach it, mark the assignment as ended instead, so the history is kept.',
      '$name\nL’enseignant perd immédiatement l’accès à cette classe. S’il l’a réellement assurée, marquez plutôt l’affectation comme terminée pour garder l’historique.',
    ),
    action: t('Remove', 'Supprimer'),
    danger: true,
  );
  if (!sure || !context.mounted) return;
  await runNow(
    context,
    () => context.session.run('remove-teacher-assignment', {
      'teacherAssignmentId': row.id,
    }, touches: assignmentTouches),
    done: t('Assignment removed.', 'Affectation supprimée.'),
  );
}

/// Who teaches what, for the whole school. Subjects and classes nobody has
/// yet are part of the list, because they are what this page is opened for.
class AssignmentsPage extends StatelessWidget {
  const AssignmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final manages = assignsTeachers(work);
    return ListBench(
      base: '/configuration/tools/teacher-assignments',
      title: t('Who teaches what', 'Qui enseigne quoi'),
      description: t(
        'Assign subjects and class teachers for the open year.',
        'Affectez les matières et les professeurs principaux de l’année ouverte.',
      ),
      topics: const ['assignments', 'classes', 'subjects', 'teachers'],
      search: t('Teacher, class or subject', 'Enseignant, classe ou matière'),
      load: (query) async {
        final book = await AssignmentBook.load(context);
        final active = [
          for (final row in book.rows)
            if (row['status'] == 'active') row,
        ];
        final held = {for (final row in active) ?row.opt('classSubjectId')};
        final led = {
          for (final row in active)
            if (row['kind'] == 'homeroom') row.s('classGroupId'),
        };
        final rows = <Json>[
          for (final group in book.classes) ...[
            if (!led.contains(group.id))
              {
                'id': 'homeroom:${group.id}',
                'classId': group.id,
                'role': t('Class teacher', 'Professeur principal'),
                'missing': true,
              },
            for (final row in active)
              if (book.classOf(row) == group.id)
                {
                  ...row,
                  'classId': group.id,
                  'role': dutyName(row, book, lang),
                  'teacher': personName(book.teachers[row['teacherId']] ?? const {}),
                },
            for (final offer in book.offers.values)
              if (offer.classId == group.id && offer.offered && !held.contains(offer.id))
                {
                  'id': 'offer:${offer.id}',
                  'classId': group.id,
                  'role': catalogLabel(offer.subject, lang.code),
                  'missing': true,
                },
          ],
        ];
        return ListPage.all(
          [
            for (final row in rows) {...row, 'className': book.className(row.s('classId'))},
          ],
          query,
          extra: book,
          search: (row) => [row['role'], row['teacher'], row['className']],
          where: (row) =>
              (query['class'] == null || row['classId'] == query['class']) &&
              (query['teacher'] == null || row['teacherId'] == query['teacher']) &&
              (query['state'] == null || (query['state'] == 'missing') == row.on('missing')),
        );
      },
      labelOf: (row) => '${row.s('role')} ${row.s('teacher')}',
      emptyTitle: t('No class to staff yet', 'Aucune classe à pourvoir'),
      emptyIcon: Icons.co_present_outlined,
      groupOf: (row) => row.s('className'),
      intro: (context, bench, page) {
        final gaps = page?.items.where((r) => r.on('missing')).length ?? 0;
        return gaps == 0 || bench.filter('state') == 'missing'
            ? null
            : Notice(
                gaps == 1
                    ? t('1 place still has nobody.', '1 poste n’est pas encore pourvu.')
                    : t(
                        '$gaps places still have nobody.',
                        '$gaps postes ne sont pas encore pourvus.',
                      ),
                tone: Tone.warn,
                action: TextButton(
                  onPressed: () => bench.setFilter({'state': 'missing'}),
                  child: Text(t('Show only these', 'N’afficher qu’eux')),
                ),
              );
      },
      actions: (context, bench, page) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Assign a teacher', 'Affecter un enseignant')),
          ),
      ],
      filters: (context, bench) {
        final book = bench.page().lastValue?.extra as AssignmentBook?;
        return [
          ChoiceFilter<String>(
            label: t('Class', 'Classe'),
            value: bench.filterOrNull('class'),
            options: {for (final c in book?.classes ?? const <Json>[]) c.id: c.s('name')},
            onChanged: (value) => bench.setFilter({'class': value}),
          ),
          ChoiceFilter<String>(
            label: t('Teacher', 'Enseignant'),
            value: bench.filterOrNull('teacher'),
            options: {
              for (final p
                  in (book?.teachers.values.toList() ?? <Json>[])
                    ..sort((a, b) => personName(a).compareTo(personName(b))))
                p.id: personName(p),
            },
            onChanged: (value) => bench.setFilter({'teacher': value}),
          ),
          ChoiceFilter<String>(
            label: t('State', 'État'),
            value: bench.filterOrNull('state'),
            options: {'missing': t('Nobody yet', 'À pourvoir'), 'held': t('Assigned', 'Pourvus')},
            onChanged: (value) => bench.setFilter({'state': value}),
          ),
        ];
      },
      csvName: 'teacher-assignments',
      csv: [
        (t('Class', 'Classe'), (r) => r['className']),
        (t('Subject', 'Matière'), (r) => r['role']),
        (t('Teacher', 'Enseignant'), (r) => r['teacher']),
      ],
      columns: [
        Col(
          label: t('Subject', 'Matière'),
          flex: 3,
          cell: (_, row) => TwoLine(row.s('role'), row.opt('responsibility')),
        ),
        Col(
          label: t('Teacher', 'Enseignant'),
          flex: 3,
          cell: (_, row) => row.on('missing')
              ? StatusPill(t('Nobody yet', 'À pourvoir'), tone: Tone.warn)
              : TwoLine(row.s('teacher'), assignmentDates(row, lang)),
        ),
      ],
      panel: (context, bench, id, row) {
        final book = bench.page().lastValue?.extra as AssignmentBook?;
        if (book == null) return null;
        if (id == null) {
          return bench.action == 'new' && manages ? AssignmentForm(bench, book) : null;
        }
        final [kind, ...rest] = id.split(':');
        if (rest.isNotEmpty) {
          final target = rest.join(':');
          return !manages
              ? null
              : AssignmentForm(
                  bench,
                  book,
                  key: ValueKey(id),
                  offer: kind == 'offer' ? target : null,
                  homeroomOf: kind == 'homeroom' ? target : null,
                );
        }
        if (row == null) return MissingRecord(bench);
        if (bench.action == 'edit' && manages) return AssignmentForm(bench, book, row: row);
        final person = book.teachers[row['teacherId']];
        return Inspector(
          title: row.s('role'),
          subtitle: Text(book.className(row.s('classId'))),
          onClose: bench.close,
          actions: [
            if (manages) ...[
              FilledButton.tonal(
                onPressed: () => bench.act('edit'),
                child: Text(t('Edit', 'Modifier')),
              ),
              TextButton(
                onPressed: () => removeAssignment(
                  context,
                  row,
                  '${row.s('teacher')} · ${row.s('role')} · ${book.className(row.s('classId'))}',
                ),
                child: Text(t('Remove', 'Supprimer')),
              ),
            ],
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (person != null) PersonLink(person, kind: 'teacher'),
              Facts([
                (
                  t('Dates', 'Dates'),
                  assignmentDates(row, lang) ?? t('Whole year', 'Toute l’année'),
                ),
                if (row.opt('responsibility') != null)
                  (t('Note', 'Précision'), row.s('responsibility')),
              ]),
            ],
          ),
        );
      },
    );
  }
}

/// A teacher's assignments, on their record.
class TeacherAssignments extends StatelessWidget {
  const TeacherAssignments(this.bench, this.person, {super.key});
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final manages = assignsTeachers(work);
    final today = schoolToday(work);
    return Reads<AssignmentBook>(
      key: ValueKey(person.id),
      topics: const ['assignments', 'classes', 'subjects'],
      load: () => AssignmentBook.load(context, teacherId: person.id),
      builder: (context, book) {
        bool over(Json row) =>
            row['status'] == 'ended' ||
            row.opt('endsAt') != null && row.day('endsAt').compareTo(today) < 0;
        final byClass = <String, List<Json>>{};
        for (final row in book.rows.where((r) => !over(r))) {
          (byClass[book.classOf(row)] ??= []).add(row);
        }
        final past = book.rows.where(over).toList();
        Widget line(Json row) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: TwoLine(
                  dutyName(row, book, lang),
                  [?assignmentDates(row, lang), ?row.opt('responsibility')].join(' · '),
                ),
              ),
              if (manages) ...[
                IconButton(
                  tooltip: t('Edit', 'Modifier'),
                  iconSize: 18,
                  onPressed: () => bench.act('assign', on: row.id),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: t('Remove', 'Supprimer'),
                  iconSize: 18,
                  onPressed: () => removeAssignment(
                    context,
                    row,
                    '${dutyName(row, book, lang)} · ${book.className(book.classOf(row))}',
                  ),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (manages)
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonal(
                  onPressed: () => bench.act('assign'),
                  child: Text(t('Assign subjects', 'Affecter des matières')),
                ),
              ),
            if (byClass.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Gap.md),
                child: Notice(
                  t(
                    'Teaches no class this year, so they see no class in the app.',
                    'N’enseigne dans aucune classe cette année et n’en voit donc aucune dans l’application.',
                  ),
                ),
              ),
            for (final e in byClass.entries) ...[
              SectionTitle(
                book.className(e.key).isEmpty
                    ? t('A class you cannot open', 'Une classe hors de votre accès')
                    : book.className(e.key),
                trailing: !work.can('TIMETABLE_READ') || book.className(e.key).isEmpty
                    ? null
                    : TextButton(
                        onPressed: () =>
                            context.nav.open('/classes/${Uri.encodeComponent(e.key)}/timetable'),
                        child: Text(t('Timetable', 'Emploi du temps')),
                      ),
              ),
              for (final row in e.value) line(row),
            ],
            if (past.isNotEmpty) ...[
              SectionTitle(t('Ended', 'Terminées')),
              for (final row in past)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(width: 90, child: Text(book.className(book.classOf(row)))),
                      Expanded(child: line(row)),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}
