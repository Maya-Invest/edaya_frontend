import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/people.dart';
import 'assignments.dart';
import 'availability.dart';
import 'teacher_record.dart';

const _yearly = {'declaredDisciplines', 'declaredHours'};

class TeachersPage extends StatefulWidget {
  const TeachersPage({super.key});

  @override
  State<TeachersPage> createState() => _TeachersPageState();
}

class _TeachersPageState extends State<TeachersPage> with LevitStateMixin {
  late final _shown = own(LxVar<Set<String>>(savedColumns('teachers') ?? const {}));

  Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    final lang = context.lang;
    final book = context.book;
    final api = work.client;
    final data = await api.getTeacherDirectory({
      'q': query.text.isEmpty ? null : query.text,
      'status': query['status'],
      'sort': query.sort,
      'sortDir': query.descending ? 'desc' : null,
      'offset': query.offset,
      'limit': pageSize,
    });
    final counts = data.obj('assignmentCounts');
    final rows = {
      for (final row in data.list('teachers'))
        row.id: <String, dynamic>{...row, 'assignments': counts[row.id] ?? 0},
    };
    final shown = _shown.value;
    if (work.yearId != null && rows.isNotEmpty) {
      final only = {
        'academicYearId': work.yearId,
        'teacherId': {r'$in': rows.keys.toList()},
      };
      if (shown.any(_yearly.contains)) {
        final (years, disciplines) = await (
          api.teacherAcademicYearProfiles.listAll({...only, 'schoolId': work.schoolId}),
          api.academicDisciplines.listAll({'schoolId': work.schoolId}),
        ).wait;
        final names = namesOf(disciplines);
        for (final year in years) {
          rows[year['teacherId']]?.addAll({
            'declaredDisciplines': year
                .strings('disciplineIds')
                .map((id) => names[id] ?? id)
                .join(', '),
            if (year.n('declaredHours') != null)
              'declaredHours':
                  '${lang.number(year.n('declaredHours')!)} '
                  '${hoursPeriodName(year.opt('hoursPeriod'), year.opt('hoursPeriodLabel'), lang.t)}',
          });
        }
      }
      if (shown.contains('assignmentSummary')) {
        final (all, classes) = await (api.teacherAssignments.listAll(only), book.classes()).wait;
        final names = namesOf(classes);
        for (final row in rows.values) {
          row['assignmentSummary'] = {
            for (final a in all)
              if (a['teacherId'] == row['id'] && a['status'] == 'active')
                names[a['classGroupId']] ?? '…',
          }.join(', ');
        }
      }
      if (shown.contains('availabilitySummary')) {
        for (final rule in await api.teacherUnavailabilities.listAll(only)) {
          final row = rows[rule['teacherId']];
          if (row == null || rule['isActive'] == false) continue;
          row['availabilitySummary'] = [
            ?row.opt('availabilitySummary'),
            awayText(work, rule, lang),
          ].join('; ');
        }
      }
    }
    final total = data.i('total');
    return ListPage(
      rows.values.toList(),
      offset: query.offset,
      total: total,
      more: rows.isNotEmpty && query.offset + rows.length < total,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final manages = assignsTeachers(context.work);
    final optional = {
      'phone': t('Phone', 'Téléphone'),
      'email': t('Email', 'Courriel'),
      'sourceFullName': t('Supplied full name', 'Nom complet fourni'),
      'account': t('Account', 'Compte'),
      'declaredDisciplines': t('Disciplines', 'Disciplines'),
      'declaredHours': t('Declared hours', 'Heures déclarées'),
      'assignmentSummary': t('Classes taught', 'Classes'),
      'availabilitySummary': t('Unavailable', 'Indisponibilités'),
    };
    String text(Json row, String key) => key == 'account'
        ? (row.opt('subjectId') == null ? t('Not linked', 'Non lié') : t('Linked', 'Lié'))
        : row.opt(key) ?? '—';
    return LWatch(() {
      if (context.nav.location.queryParameters['view'] == 'assignments') {
        return const _AssignedTeachers();
      }
      final shown = _shown();
      return ListBench(
        base: '/school/teachers',
        title: t('Teachers', 'Enseignants'),
        byPath: true,
        wide: true,
        topics: const ['teachers', 'assignments', 'teacher-years', 'availability'],
        load: (query) => _load(context, query),
        search: t('Name, identifier, phone or email', 'Nom, matricule, téléphone ou courriel'),
        labelOf: personName,
        emptyTitle: t('No teacher yet', 'Aucun enseignant pour le moment'),
        emptyIcon: Icons.co_present_outlined,
        actions: (context, bench, _) => [
          if (manages)
            FilledButton.icon(
              onPressed: bench.create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(t('Add a teacher', 'Ajouter un enseignant')),
            ),
        ],
        filters: (context, bench) => [
          ChoiceFilter<String>(
            label: t('Status', 'Statut'),
            value: bench.filterOrNull('status'),
            options: {'active': t('Active', 'Actifs'), 'inactive': t('Suspended', 'Suspendus')},
            onChanged: (value) => bench.setFilter({'status': value}),
          ),
          ColumnPicker(
            options: optional,
            shown: shown,
            onChanged: (keys) {
              final needs = keys
                  .difference(shown)
                  .any(const {..._yearly, 'assignmentSummary', 'availabilitySummary'}.contains);
              _shown.value = keys;
              saveColumns('teachers', keys);
              if (needs) bench.refresh();
            },
          ),
        ],
        leading: (context, row) => Portrait(row),
        columns: [
          Col(
            label: t('Teacher', 'Enseignant'),
            flex: 3,
            sort: 'name',
            cell: (_, row) => TwoLine(personName(row), row.opt('identifier')),
          ),
          Col(
            label: t('Assignments', 'Affectations'),
            width: 130,
            end: true,
            from: 420,
            sort: 'assignments',
            cell: (_, row) => row.i('assignments') == 0
                ? StatusPill(t('None', 'Aucune'), tone: Tone.warn)
                : Cell('${row['assignments']}'),
          ),
          Col(
            label: t('Status', 'Statut'),
            width: 120,
            from: 560,
            sort: 'status',
            cell: (_, row) => PersonStatus(lifeCycle(row)),
          ),
          for (final key in shown)
            if (optional[key] case final label?)
              Col(label: label, flex: 2, from: 860, cell: (_, row) => Cell(text(row, key))),
        ],
        csvName: 'teachers',
        csv: [
          (t('Identifier', 'Matricule'), (r) => r['identifier']),
          (t('Last name', 'Nom'), (r) => r['lastName']),
          (t('First name', 'Prénom'), (r) => r['firstName']),
          (t('Assignments', 'Affectations'), (r) => r['assignments']),
          (t('Status', 'Statut'), (r) => lifeCycle(r)),
          for (final key in shown)
            if (optional[key] case final label?) (label, (r) => text(r, key)),
        ],
        panel: (context, bench, id, row) => id == null
            ? bench.action == 'new' && manages
                  ? teacherForm(context, bench)
                  : null
            : TeacherRecord(bench, id),
      );
    });
  }
}

/// The former assignment list searches duties as well as names. Narrow the
/// active assignments before grouping them by teacher, across the whole year.
class _AssignedTeachers extends StatelessWidget {
  const _AssignedTeachers();

  Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    if (work.yearId == null) return const ListPage([], total: 0);
    final lang = context.lang;
    final book = await AssignmentBook.load(context);
    final classes = namesOf([
      for (final row in book.classes)
        if (row['schoolId'] == work.schoolId) row,
    ]);
    final teachers = {
      for (final teacher in book.teachers.values)
        if (teacher['schoolId'] == work.schoolId) teacher.id: personName(teacher),
    };
    final duties = <String, List<String>>{};
    for (final row in book.rows) {
      if (row['status'] != 'active') continue;
      final id = row.s('teacherId'), group = book.classOf(row);
      if (!teachers.containsKey(id) || !classes.containsKey(group)) continue;
      if (query['teacher'] != null && query['teacher'] != id) continue;
      if (query['class'] != null && query['class'] != group) continue;
      final label = '${classes[group]} · ${dutyName(row, book, lang)}';
      final subject = book.offers[row['classSubjectId']]?.subject;
      if (!matches(query.text, [teachers[id], label, subject])) continue;
      (duties[id] ??= []).add(label);
    }
    final rows = <Json>[
      for (final e in duties.entries)
        {
          ...book.teachers[e.key]!,
          'summary': (e.value..sort()).join(', '),
          'count': e.value.length,
        },
    ]..sort((a, b) => personName(a).compareTo(personName(b)));
    return ListPage(rows, total: rows.length, extra: {'class': classes, 'teacher': teachers});
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return ListBench(
      base: '/school/teachers',
      title: t('Teacher assignments', 'Affectations des enseignants'),
      byPath: true,
      wide: true,
      topics: assignmentTouches,
      defaults: const {'view': 'assignments'},
      load: (query) => _load(context, query),
      search: t('Teacher, class or subject', 'Enseignant, classe ou matière'),
      labelOf: personName,
      emptyTitle: t('No assignments this year', 'Aucune affectation cette année'),
      filters: (context, bench) {
        final choices = bench.page().lastValue?.extra as Map<String, Map<String, String>>?;
        return [
          for (final (key, label) in [
            ('class', t('Class', 'Classe')),
            ('teacher', t('Teacher', 'Enseignant')),
          ])
            ChoiceFilter<String>(
              label: label,
              value: bench.filterOrNull(key),
              options: choices?[key] ?? const {},
              onChanged: (value) => bench.setFilter({key: value}),
            ),
        ];
      },
      columns: [
        Col(
          label: t('Teacher', 'Enseignant'),
          cell: (_, row) => TwoLine(personName(row), row.s('summary')),
        ),
        Col(
          label: t('Assignments', 'Affectations'),
          width: 130,
          end: true,
          from: 420,
          cell: (_, row) => Cell('${row['count']}'),
        ),
      ],
      panel: (context, bench, id, row) =>
          id == null || row == null || bench.page() is! LxSuccess<ListPage>
          ? null
          : TeacherRecord(bench, id),
    );
  }
}

Widget teacherForm(BuildContext context, Bench bench, {Json? person}) {
  final t = context.t;
  final work = context.work;
  final session = context.session;
  final row = person ?? const <String, dynamic>{};
  return FormPanel.on(
    bench,
    title: person == null
        ? t('Add a teacher', 'Ajouter un enseignant')
        : t('Edit ${personName(person)}', 'Modifier ${personName(person)}'),
    submit: person == null ? t('Add teacher', 'Ajouter') : t('Save', 'Enregistrer'),
    done: person == null ? t('Teacher added.', 'Enseignant ajouté.') : t('Saved.', 'Enregistré.'),
    draft: 'teacher-${person?.id ?? 'new'}',
    allowUnchanged: person == null,
    items: [
      PairItem(
        TextItem('lastName', t('Last name', 'Nom'), initial: row.s('lastName'), max: 100),
        TextItem('firstName', t('First name', 'Prénom'), initial: row.s('firstName'), max: 100),
      ),
      PairItem(
        TextItem(
          'phone',
          t('Phone', 'Téléphone'),
          initial: row.s('phone'),
          required: false,
          kind: TextInputType.phone,
          hint: '+225 07 00 00 00 00',
        ),
        TextItem(
          'email',
          t('Email address', 'Adresse courriel'),
          initial: row.s('email'),
          required: false,
          kind: TextInputType.emailAddress,
          check: checkEmail(t),
        ),
      ),
      if (person == null || person.opt('identifier') == null)
        TextItem(
          'identifier',
          t('Identifier', 'Matricule'),
          required: false,
          check: checkIdentifier(t),
          help: t('Leave empty to get the next one.', 'Laissez vide pour obtenir le suivant.'),
        ),
      TextItem(
        'sourceFullName',
        t('Name as supplied', 'Nom complet fourni'),
        initial: row.s('sourceFullName'),
        required: false,
        help: t(
          'Only if the official papers write it differently.',
          'Seulement si les pièces officielles l’écrivent autrement.',
        ),
      ),
      if (person == null)
        ToggleItem(
          'invite',
          t('Email an invitation now', 'Envoyer une invitation maintenant'),
          initial: true,
          when: (v) => v.opt('email') != null,
        ),
    ],
    onSubmit: (values) async {
      final body = {
        for (final key in const ['firstName', 'lastName']) key: values.s(key),
        for (final key in const ['email', 'phone', 'sourceFullName']) key: values.opt(key),
        'identifier': ?values.opt('identifier')?.toUpperCase(),
      };
      if (person != null) {
        await session.run(
          'update-teacher-profile',
          {'teacherId': person.id, ...body},
          touches: const ['teachers'],
        );
        return;
      }
      final id = values.s(PanelForm.identity);
      await session.once(
        'teacher-$id',
        () => session.run(
          'register-teacher',
          {'id': id, 'schoolId': work.schoolId, 'isActive': true, ...body},
          touches: const ['teachers'],
        ),
      );
      String? unsent;
      if (values['invite'] == true && values.opt('email') != null) {
        try {
          await session.once(
            'invite-$id',
            () => session.run(
              'send-account-invitation',
              {
                'kind': 'teacher',
                'targetId': id,
                'locale': work.school.opt('defaultLocale') ?? 'fr',
                'contactChannel': 'email',
                'contactValue': values.s('email'),
              },
              touches: const ['invitations'],
            ),
          );
        } catch (error) {
          unsent = describeError(error, t);
        }
      }
      if (!context.mounted) return;
      if (unsent != null) {
        showToast(
          ScaffoldMessenger.of(context),
          t(
            'Added, but the invitation was not sent. $unsent Send it from the record.',
            'Ajouté, mais l’invitation n’est pas partie. $unsent Renvoyez-la depuis la fiche.',
          ),
          tone: Tone.warn,
        );
      }
      // The next thing to do for a new teacher is to give them classes.
      bench.opensNext(id, tab: work.yearId == null ? '' : 'assignments');
    },
  );
}
