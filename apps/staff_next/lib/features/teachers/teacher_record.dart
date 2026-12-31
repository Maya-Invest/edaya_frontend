import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/book.dart' show natural;
import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../assessments/assessment.dart';
import '../assessments/assessments.dart' show kindName;
import '../shared/documents.dart';
import '../shared/invitations.dart';
import '../shared/list_bench.dart';
import '../shared/people.dart';
import '../shared/people_forms.dart';
import '../shared/terms.dart';
import '../timetable/class_timetable.dart' show boardItem;
import '../timetable/lesson_forms.dart' show decimalOf;
import '../timetable/timetable.dart';
import '../timetable/week_board.dart';
import 'assignments.dart';
import 'availability.dart';
import 'quick_login.dart';
import 'teachers.dart';

const _assesses = ['ASSESSMENT_READ', 'ASSESSMENT_MANAGE', 'GRADE_READ', 'GRADE_MANAGE'];

class TeacherRecord extends StatelessWidget {
  const TeacherRecord(this.bench, this.id, {super.key});
  final Bench bench;
  final String id;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    return Reads<Json>(
      key: ValueKey(id),
      topics: const ['teachers'],
      load: () => work.client.teachers.get(id),
      waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
      failed: (context, error, retry) => ReadFailure(bench, error, retry),
      builder: (context, person) {
        final manages = assignsTeachers(work);
        final admin = administers(work);
        final year = work.yearId != null;
        return switch (bench.action) {
              'edit' when manages => teacherForm(context, bench, person: person),
              'identifier' when manages => identifierForm(
                context,
                bench,
                group: 'teachers',
                row: person,
                touches: const ['teachers'],
              ),
              'invite' when invites(work) => InviteForm(bench: bench, kind: 'teacher', row: person),
              'annual' when admin && year => _AnnualForm(bench, person),
              'code' when admin => QuickLoginForm(bench, person),
              'away' when admin && year => AwayForm(bench, person),
              'assign' when manages && year => FormRead<AssignmentBook>(
                bench,
                load: () => AssignmentBook.load(context, teacherId: id),
                builder: (context, book) => AssignmentForm(
                  bench,
                  book,
                  teacher: person,
                  row: book.rows.where((r) => r.id == bench.subject).firstOrNull,
                ),
              ),
              'void' when context.can('DOCUMENT_VOID') => voidDocument(
                context,
                bench,
                personName(person),
              ),
              _ => null,
            } ??
            _file(context, person, manages);
      },
    );
  }

  Widget _file(BuildContext context, Json person, bool manages) {
    final t = context.t;
    final work = context.work;
    final year = work.yearId != null;
    final tabs = {
      '': t('Profile', 'Fiche'),
      if (year) ...{
        'assignments': t('Classes', 'Classes'),
        if (work.can('TIMETABLE_READ')) 'timetable': t('Timetable', 'Emploi du temps'),
        if (context.canAny(const ['STAFF_READ', 'ACCESS_CONTROL_READ']))
          'availability': t('Availability', 'Disponibilités'),
        if (context.canAny(_assesses)) 'evaluations': t('Assessments', 'Évaluations'),
        if (work.can('FAMILY_FEEDBACK_CAMPAIGN_READ'))
          'family-feedback': t('Family feedback', 'Avis des familles'),
        if (work.can('TIMETABLE_READ')) 'documents': t('Documents', 'Documents'),
      },
    };
    final tab = tabs.containsKey(bench.tab) ? bench.tab : '';
    final active = person['isActive'] != false;
    final next = bench.neighbour(1), previous = bench.neighbour(-1);
    return Inspector(
      cards: true,
      title: personName(person),
      leading: Portrait(person, size: 48),
      subtitle: person.opt('identifier') == null ? null : Text(person.s('identifier')),
      status: [if (!active) const PersonStatus('inactive')],
      onClose: bench.close,
      tabs: TabStrip(value: tab, tabs: tabs, onChanged: bench.show),
      trailing: [
        IconButton(
          tooltip: t('Previous teacher', 'Enseignant précédent'),
          onPressed: previous == null ? null : () => bench.open(previous),
          icon: const Icon(Icons.keyboard_arrow_up),
        ),
        IconButton(
          tooltip: t('Next teacher', 'Enseignant suivant'),
          onPressed: next == null ? null : () => bench.open(next),
          icon: const Icon(Icons.keyboard_arrow_down),
        ),
      ],
      actions: [
        if (manages) ...[
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),
          Popover(
            width: 240,
            anchor: (context, toggle, _) =>
                OutlinedButton(onPressed: toggle, child: Text(t('More', 'Plus'))),
            content: (_, close) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PopoverOption(
                  label: t('Change photo', 'Changer la photo'),
                  onTap: () {
                    close();
                    changePhoto(
                      context,
                      kind: 'teacher',
                      actor: id,
                      save: (path) => context.session.run(
                        'update-teacher-profile',
                        {'teacherId': id, 'photoUrl': path},
                        touches: const ['teachers'],
                      ),
                    );
                  },
                ),
                if (person.opt('identifier') != null)
                  PopoverOption(
                    label: t('Correct the identifier', 'Corriger le matricule'),
                    onTap: () {
                      close();
                      bench.act('identifier');
                    },
                  ),
                PopoverOption(
                  label: active
                      ? t('Suspend access', 'Suspendre l’accès')
                      : t('Restore access', 'Rétablir l’accès'),
                  onTap: () {
                    close();
                    _toggle(context, person, active);
                  },
                ),
                PopoverOption(
                  label: t('Remove', 'Supprimer'),
                  onTap: () {
                    close();
                    _remove(context, person);
                  },
                ),
              ],
            ),
          ),
        ],
      ],
      child: switch (tab) {
        'assignments' => TeacherAssignments(bench, person),
        'timetable' => _Week(person),
        'availability' => TeacherAvailability(bench, person),
        'evaluations' => _Marks(bench, person),
        'family-feedback' => _Feedback(person),
        'documents' => _Documents(bench, person),
        _ => _Profile(bench, person),
      },
    );
  }

  Future<void> _toggle(BuildContext context, Json person, bool active) async {
    final t = context.t;
    if (active) {
      final sure = await confirm(
        context,
        title: t('Suspend ${personName(person)}?', 'Suspendre l’accès de ${personName(person)} ?'),
        detail: t(
          'They can no longer open the school in the app. Their classes and marks are kept.',
          'L’école ne s’ouvrira plus dans son application. Ses classes et ses notes sont conservées.',
        ),
        action: t('Suspend', 'Suspendre'),
        danger: true,
      );
      if (!sure || !context.mounted) return;
    }
    await runNow(
      context,
      () => context.session.run(
        'update-teacher-status',
        {'teacherId': id, 'isActive': !active},
        touches: const ['teachers'],
      ),
      done: active
          ? t('Access suspended.', 'Accès suspendu.')
          : t('Access restored.', 'Accès rétabli.'),
    );
  }

  Future<void> _remove(BuildContext context, Json person) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Remove ${personName(person)}?', 'Supprimer ${personName(person)} ?'),
      detail: t(
        'Their record and their access to this school end. To keep the record, suspend the access instead.',
        'Sa fiche et son accès à l’école prennent fin. Pour garder la fiche, suspendez plutôt l’accès.',
      ),
      action: t('Remove', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(
      context,
      () => context.session.run(
        'remove-teacher',
        {'teacherId': id},
        touches: const ['teachers', 'assignments'],
      ),
      done: t('Teacher removed.', 'Enseignant supprimé.'),
    );
    if (gone) bench.close();
  }
}

String hoursPeriodName(String? key, String? label, Translate t) => switch (key) {
  'week' => t('a week', 'par semaine'),
  'month' => t('a month', 'par mois'),
  'term' => t('a term', 'par période'),
  'academic_year' => t('a year', 'par année scolaire'),
  'other' => label ?? '',
  _ => '',
};

typedef _Annual = ({Json? record, List<Json> disciplines});

Future<_Annual> _annual(Workspace work, String teacher) async {
  final (records, disciplines) = await (
    work.client.teacherAcademicYearProfiles.listAll({
      'teacherId': teacher,
      'schoolId': work.schoolId,
      'academicYearId': work.yearId,
    }),
    work.client.academicDisciplines.listAll({'schoolId': work.schoolId}),
  ).wait;
  return (
    record: records.where((r) => r['academicYearId'] == work.yearId).firstOrNull,
    disciplines: disciplines,
  );
}

class _Profile extends StatelessWidget {
  const _Profile(this.bench, this.person);
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final admin = administers(work);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          t('Contact', 'Coordonnées'),
          children: [
            Contacts(person),
            if (person.opt('sourceFullName') case final given?)
              Facts([(t('Name as supplied', 'Nom complet fourni'), given)]),
          ],
        ),

        if (work.yearId != null)
          Reads<_Annual>(
            key: ValueKey(person.id),
            topics: const ['teacher-years', 'disciplines'],
            load: () => _annual(work, person.id),
            failed: (_, _, _) => const SizedBox.shrink(),
            builder: (context, data) {
              final record = data.record;
              final names = namesOf(data.disciplines);
              return SectionCard(
                t('For ${work.year?.s('name')}', 'Pour ${work.year?.s('name')}'),
                trailing: !admin
                    ? null
                    : TextButton(
                        onPressed: () => bench.act('annual'),
                        child: Text(
                          record == null ? t('Fill in', 'Renseigner') : t('Change', 'Changer'),
                        ),
                      ),
                children: [
                  if (record == null)
                    Text(
                      t(
                        'Disciplines and hours are not filled in.',
                        'Disciplines et heures non renseignées.',
                      ),
                      style: context.type.bodySmall,
                    )
                  else
                    Facts([
                      (
                        t('Disciplines', 'Disciplines'),
                        record.strings('disciplineIds').isEmpty
                            ? '—'
                            : record
                                  .strings('disciplineIds')
                                  .map((id) => names[id] ?? id)
                                  .join(', '),
                      ),
                      (
                        t('Declared hours', 'Heures déclarées'),
                        record.n('declaredHours') == null
                            ? '—'
                            : '${lang.number(record.n('declaredHours')!)} '
                                  '${hoursPeriodName(record.opt('hoursPeriod'), record.opt('hoursPeriodLabel'), t)}',
                      ),
                    ]),
                ],
              );
            },
          ),
        AccountAccess(bench: bench, kind: 'teacher', row: person),
        if (admin && person.opt('subjectId') != null && person['isActive'] != false)
          QuickLogin(bench, person),
      ],
    );
  }
}

class _AnnualForm extends StatelessWidget {
  const _AnnualForm(this.bench, this.person);
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) => FormRead<_Annual>(
    bench,
    load: () => _annual(context.work, person.id),
    builder: (context, data) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      final record = data.record;
      final held = record?.strings('disciplineIds').toSet() ?? const <String>{};
      final choices = [
        for (final d in data.disciplines)
          if (d['isActive'] != false || held.contains(d.id)) Pick(d.id, d.s('name')),
      ];
      return FormPanel.on(
        bench,
        title: t('This year', 'Cette année'),
        subtitle: Text('${personName(person)} · ${work.year?.s('name')}'),
        submit: t('Save', 'Enregistrer'),
        done: t('Saved.', 'Enregistré.'),
        items: [
          ManyItem(
            'disciplines',
            t('Disciplines', 'Disciplines'),
            search: searchIn(choices),
            initial: {
              for (final c in choices)
                if (held.contains(c.id)) c.id: c.label,
            },
          ),
          PairItem(
            TextItem(
              'hours',
              t('Declared hours', 'Heures déclarées'),
              initial: record?.s('declaredHours') ?? '',
              required: false,
              kind: const TextInputType.numberWithOptions(decimal: true),
              check: (value) => value.trim().isEmpty || (decimalOf(value) ?? -1) >= 0
                  ? null
                  : t('Enter a number.', 'Saisissez un nombre.'),
            ),
            ChoiceItem(
              'period',
              t('Per', 'Par'),
              initial: record?.opt('hoursPeriod') ?? 'unspecified',
              options: {
                'unspecified': t('Not specified', 'Non précisé'),
                'week': t('Week', 'Semaine'),
                'month': t('Month', 'Mois'),
                'term': t('Term', 'Période'),
                'academic_year': t('School year', 'Année scolaire'),
                'other': t('Other', 'Autre'),
              },
            ),
          ),
          TextItem(
            'label',
            t('Which one?', 'Laquelle ?'),
            initial: record?.s('hoursPeriodLabel') ?? '',
            when: (v) => v['period'] == 'other',
          ),
          if (record != null)
            ToggleItem(
              'clear',
              t('Clear everything for this year', 'Tout effacer pour cette année'),
            ),
        ],
        onSubmit: (values) => values['clear'] == true
            ? session.run(
                'remove-teacher-academic-year-profile',
                {'id': record!.id},
                touches: const ['teacher-years', 'teachers'],
              )
            : session.run(
                'upsert-teacher-academic-year-profile',
                {
                  'teacherId': person.id,
                  'academicYearId': work.yearId,
                  'disciplineIds': (values['disciplines'] as Map).keys.toList(),
                  'declaredHours': decimalOf(values.s('hours')),
                  'hoursPeriod': values['period'],
                  'hoursPeriodLabel': values['period'] == 'other' ? values.s('label') : null,
                },
                touches: const ['teacher-years', 'teachers'],
              ),
      );
    },
  );
}

/// The teacher's lessons in every class, week by week.
class _Week extends StatelessWidget {
  const _Week(this.person);
  final Json person;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final first = dayOf(work.year?.day('startDate')), last = dayOf(work.year?.day('endDate'));
    if (first == null || last == null) return const NoTerms();
    return Reads<(List<Happening>, Map<String, String>)>(
      key: ValueKey(person.id),
      topics: const ['timetable'],
      load: () async {
        final book = context.book;
        // A day on each side covers schools away from Greenwich.
        final data = await work.client.getTeacherTimetable({
          'teacherId': person.id,
          'startDate': dayKey(addDays(first, -1)),
          'endDate': dayKey(addDays(last, 1)),
        });
        if (data['teacherId'] != person.id) throw ApiError(403, null);
        var classes = const <String, String>{};
        try {
          classes = namesOf(await book.classes());
        } catch (_) {
          // Shown without the class name.
        }
        return (
          [
            for (final e in data.list('events'))
              if (e['classGroupId'] != null &&
                  const {'lesson', 'assessment'}.contains(e['kind']) &&
                  e.at('startsAt') != null &&
                  e.at('endsAt') != null)
                Happening.event(e),
          ],
          classes,
        );
      },
      builder: (context, data) {
        final (events, classes) = data;
        final monday = openingWeek(work, context.nav.location.queryParameters['week']);
        final slices = weekOf(work, events, monday);
        final minutes = slices
            .where((s) => s.event.isLesson && !s.event.cancelled)
            .fold(0, (sum, s) => sum + ((s.end ?? s.start) - s.start));
        return SectionCard(
          null,
          children: [
            Wrap(
              spacing: Gap.md,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                WeekBar(
                  monday: monday,
                  today: dayOf(schoolToday(work)),
                  first: first,
                  last: last,
                  onChanged: (day) => context.nav.set({'week': dayKey(day)}),
                ),
                Text(
                  t(
                    '${context.lang.number(minutes / 60)} hours this week',
                    '${context.lang.number(minutes / 60)} heures cette semaine',
                  ),
                  style: context.type.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            if (slices.isEmpty)
              Notice(t('Nothing planned this week.', 'Rien de prévu cette semaine.')),
            SizedBox(
              height: 620,
              child: WeekBoard(
                monday: monday,
                today: dayOf(schoolToday(work)),
                items: [
                  for (final slice in slices)
                    boardItem(context, slice, className: classes[slice.event.classId]),
                ],
                onOpen: (item) {
                  final event = events.firstWhere((e) => e.id == item.id);
                  final at = '/classes/${Uri.encodeComponent(event.classId)}';
                  if (event.isLesson) {
                    context.nav.open('$at/timetable/${Uri.encodeComponent(event.id)}', {
                      'week': dayKey(monday),
                    });
                  } else if (context.canAny(_assesses)) {
                    context.nav.open('$at/evaluations/${Uri.encodeComponent(event.id)}');
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Marks extends StatelessWidget {
  const _Marks(this.bench, this.person);
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final terms = schoolPeriods(work);
    if (terms.isEmpty) return const NoTerms();
    final term = termOf(work, bench.term)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Segmented<String>(
            value: term.id,
            label: t('Term', 'Période'),
            options: {for (final p in terms) p.id: p.s('name')},
            onChanged: (id) {
              rememberSchoolPeriod(work, id);
              bench.setTerm(id);
            },
          ),
        ),
        const SizedBox(height: Gap.md),
        Reads<Map<Offer, List<Json>>>(
          key: ValueKey((person.id, term.id)),
          topics: const ['assessments', 'assignments'],
          load: () => _load(context, term.id),
          builder: (context, found) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (found.isEmpty)
                SectionCard(
                  null,
                  children: [
                    Text(
                      t(
                        'No assessment in their classes this term.',
                        'Aucune évaluation dans ses classes sur cette période.',
                      ),
                    ),
                  ],
                ),
              for (final e in found.entries)
                SectionCard(
                  '${e.key.className} · ${catalogLabel(e.key.subject, lang.code)}',
                  children: [
                    Ruled(gap: 0, [
                      for (final row in e.value)
                        PanelLink(
                          icon: Icons.assignment_outlined,
                          label: row.s('title'),
                          detail: [
                            kindName(row.opt('kind'), t),
                            lang.date(Assessment(row, '', null, 0).date, utc: true),
                            if (row['marksStatus'] == 'submitted')
                              t('marks submitted', 'notes transmises'),
                          ].join(' · '),
                          onTap: () => context.nav.open(
                            '/classes/${Uri.encodeComponent(e.key.classId)}/evaluations/${Uri.encodeComponent(row.id)}',
                            {'periodId': term.id},
                          ),
                        ),
                    ]),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<Map<Offer, List<Json>>> _load(BuildContext context, String term) async {
    final work = context.work;
    final book = await AssignmentBook.load(context, teacherId: person.id);
    final levels = {for (final c in book.classes) c.id: c};
    final offers = <String, Offer>{};
    for (final row in book.rows) {
      final offer = book.offers[row['classSubjectId']];
      if (row['status'] != 'active' || row['kind'] != 'subject' || offer == null) continue;
      final group = levels[offer.classId]!;
      final scope = ClassContext(work, group.id, group.s('gradeLevelId'), group.s('name'));
      if (_assesses.any((p) => scope.allows(p, subject: offer.subjectId))) offers[offer.id] = offer;
    }
    if (offers.isEmpty) return const {};
    final found = <Offer, List<Json>>{};
    for (final row in await work.client.assessments.listAll({
      'classGroupId': {
        r'$in': {for (final o in offers.values) o.classId}.toList(),
      },
      'periodId': term,
    })) {
      if (offers[row['classSubjectId']] case final offer?) (found[offer] ??= []).add(row);
    }
    for (final list in found.values) {
      list.sort(
        (a, b) => Assessment(b, '', null, 0).date.compareTo(Assessment(a, '', null, 0).date),
      );
    }
    return Map.fromEntries(
      found.entries.toList()..sort((a, b) => natural(a.key.className, b.key.className)),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback(this.person);
  final Json person;

  @override
  Widget build(BuildContext context) => Reads<List<Json>>(
    key: ValueKey(person.id),
    topics: const ['feedback'],
    load: () async {
      final work = context.work;
      final data = await work.client.getStaffFeedbackTeacherTargets({
        'teacherId': person.id,
        'academicYearId': work.yearId,
      });
      return [
        for (final row in data.list('items'))
          if (row['academicYearId'] == work.yearId) row,
      ];
    },
    builder: (context, found) {
      final t = context.t;
      final lang = context.lang;
      final work = context.work;
      if (found.isEmpty) {
        return SectionCard(
          null,
          children: [
            Text(
              t(
                'No feedback campaign concerned this teacher this year.',
                'Aucune campagne d’avis n’a concerné cet enseignant cette année.',
              ),
            ),
          ],
        );
      }
      return SectionCard(
        t('Family feedback', 'Avis des familles'),
        children: [
          Ruled(gap: 0, [
            for (final row in found)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelLink(
                    icon: Icons.rate_review_outlined,
                    label: row.s('campaignTitle'),
                    detail: [
                      row.s('className'),
                      catalogLabel(row.s('subjectName'), lang.code),
                      if (row.opt('publishedAt') ?? row.opt('closesAt') case final at?)
                        lang.date(schoolTime(work, at)),
                    ].join(' · '),
                    onTap: () => context.nav.open(
                      '/school/family-feedback/${Uri.encodeComponent(row.s('campaignId'))}',
                    ),
                  ),
                  if (const {'published', 'archived'}.contains(row['campaignStatus']) &&
                      row['publishedAt'] != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 38, bottom: Gap.sm),
                      child: row['overallSuppressed'] == true
                          ? Text(
                              t(
                                'Too few answers to show without revealing who wrote them.',
                                'Trop peu de réponses pour les montrer sans révéler leurs auteurs.',
                              ),
                              style: context.type.bodySmall,
                            )
                          : row['overallSuppressed'] == false && row.opt('themes') != null
                          ? Text(row.s('themes'))
                          : null,
                    ),
                ],
              ),
          ]),
        ],
      );
    },
  );
}

class _Documents extends StatelessWidget {
  const _Documents(this.bench, this.person);
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return SectionCard(
      t('Timetable as a PDF', 'Emploi du temps en PDF'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: AsyncButton(
            label: t('Prepare the timetable PDF', 'Préparer l’emploi du temps en PDF'),
            icon: Icons.picture_as_pdf_outlined,
            onPressed: () => requestDocument(
              context,
              template: 'teacher-timetable.v1',
              source: person.id,
              teacherId: person.id,
            ),
          ),
        ),
        const SizedBox(height: Gap.sm),
        IssuedDocuments(
          where: {'sourceId': person.id, 'academicYearId': work.yearId},
          only: (row) => row['templateKey'] == 'teacher-timetable.v1',
          name: personName(person),
          canVoid: (row) =>
              work.can('DOCUMENT_VOID') && const {'ready', 'failed'}.contains(row['status']),
          onVoid: (row) => bench.act('void', on: row.id),
        ),
      ],
    );
  }
}
