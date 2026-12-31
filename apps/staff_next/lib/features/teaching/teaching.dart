import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/clock.dart';
import '../../app/places.dart';
import '../../core/listing.dart';
import '../../core/nav.dart';
import '../../core/school_period.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../attendance/class_attendance.dart' show DateButton;
import '../classes/class_head.dart';
import '../shared/document_panel.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';
import '../students/subject_choices.dart';
import 'lesson_log.dart';
import '../teachers/assignments.dart' show assignsTeachers;
import '../teachers/class_posts.dart';
import 'logbook.dart';
import 'teaching_subject.dart';

typedef Taught = ({TeachingSubject item, Json row});

/// What a class is taught: who teaches it, how far they are, who takes it and
/// what was written in the logbook.
class TeachingPage extends StatelessWidget {
  const TeachingPage(this.classId, {super.key});
  final String classId;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    return ListBench(
      base: '/classes/${Uri.encodeComponent(classId)}/teaching',
      title: t('Teaching', 'Enseignement'),
      above: ClassHead(classId, ClassTab.teaching),
      byPath: true,
      panelWidth: 600,
      topics: const ['subjects', 'logbook', 'assignments', 'participation'],
      search: t('Subject or teacher', 'Matière ou enseignant'),
      load: (query) async {
        final group = await ClassContext.load(work, classId);
        final items = await ClassTeachingService(group).load();
        items.sort(
          (a, b) => catalogLabel(a.title, lang.code).compareTo(catalogLabel(b.title, lang.code)),
        );
        return ListPage(
          [
            for (final item in items)
              if (item.matches(query.text, lang.code))
                {'id': item.id, 'name': catalogLabel(item.title, lang.code), 'item': item},
          ],
          total: items.length,
          extra: group,
        );
      },
      labelOf: (row) => row.s('name'),
      emptyTitle: t('No subject in this class', 'Aucune matière dans cette classe'),
      emptyDetail: t(
        'Subjects are set for the whole grade level in Set-up → Subjects.',
        'Les matières se règlent pour tout le niveau dans Configuration → Matières.',
      ),
      emptyIcon: Icons.menu_book_outlined,
      actions: (context, bench, page) => [
        if (page?.extra case final ClassContext group when group.allows('CLASS_LOGBOOK_READ'))
          OutlinedButton.icon(
            onPressed: () => bench.act('print'),
            icon: const Icon(Icons.print_outlined, size: 18),
            label: Text(t('Class logbook', 'Cahier de textes')),
          ),
      ],
      intro: (context, bench, _) => ClassTeacherLine(bench, classId),
      columns: [
        Col(label: t('Subject', 'Matière'), flex: 3, cell: (_, row) => TwoLine(row.s('name'))),
        Col(
          label: t('Teacher', 'Enseignant'),
          flex: 3,
          cell: (_, row) {
            final item = row['item'] as TeachingSubject;
            return item.instructors.isNotEmpty || !item.offered
                ? Cell(item.instructors)
                : StatusPill(t('Nobody yet', 'À pourvoir'), tone: Tone.warn);
          },
        ),
        Col(
          label: t('Programme', 'Programme'),
          width: 170,
          from: 560,
          cell: (_, row) => Progress((row['item'] as TeachingSubject).percentage),
        ),
        Col(
          label: t('Hours a week', 'Heures / semaine'),
          width: 130,
          end: true,
          from: 720,
          cell: (_, row) {
            final hours = (row['item'] as TeachingSubject).hours;
            return Cell(hours == 0 ? '—' : lang.number(hours));
          },
        ),
        Col(
          label: t('State', 'État'),
          width: 130,
          from: 640,
          cell: (_, row) {
            final item = row['item'] as TeachingSubject;
            return !item.offered
                ? StatusPill(t('Not offered', 'Non proposée'), tone: Tone.warn)
                : item.optional
                ? StatusPill(t('Optional', 'Facultative'), tone: Tone.info)
                : StatusPill(t('Required', 'Obligatoire'));
          },
        ),
      ],
      panel: (context, bench, id, row) {
        final group = bench.page().lastValue?.extra as ClassContext?;
        if (group == null) return null;
        if (id == null) {
          if (bench.action == 'assign' && assignsTeachers(work)) {
            return ClassAssignment(bench, classId);
          }
          return bench.action == 'print'
              ? DocumentPanel(
                  bench,
                  template: 'logbook.v1',
                  source: classId,
                  classId: classId,
                  name: group.name,
                  detail: t(
                    'Every subject, for the whole year.',
                    'Toutes les matières, pour toute l’année.',
                  ),
                )
              : null;
        }
        if (row == null) return MissingRecord(bench);
        final item = row['item'] as TeachingSubject;
        final logs = group.allows('CLASS_LOGBOOK_READ', subject: item.subjectId);
        final chooses = item.optional && item.offered && group.allows('ENROLLMENT_MANAGE');
        return switch (bench.action) {
              'print' when logs => _PrintLog(bench, group, item),
              'choose' when chooses => _Choosers(bench, classId, item),
              'assign' when assignsTeachers(work) => ClassAssignment(
                bench,
                classId,
                offer: item.id,
              ),
              _ => null,
            } ??
            _SubjectFile(bench, group, item, logs: logs, chooses: chooses);
      },
    );
  }
}

class Progress extends StatelessWidget {
  const Progress(this.value, {super.key});
  final num value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (value / 100).clamp(0, 1).toDouble(),
            minHeight: 6,
            backgroundColor: context.ed.fill,
            color: context.ed.primary,
          ),
        ),
      ),
      const SizedBox(width: Gap.sm),
      SizedBox(width: 42, child: Text('${value.round()} %', style: context.type.labelSmall)),
    ],
  );
}

class _SubjectFile extends StatelessWidget {
  const _SubjectFile(
    this.bench,
    this.group,
    this.item, {
    required this.logs,
    required this.chooses,
  });
  final Bench bench;
  final ClassContext group;
  final TeachingSubject item;
  final bool logs, chooses;

  String _setup(BuildContext context, String action, [String? on]) => Nav.link(
    '/configuration/structure/subjects/${Uri.encodeComponent(item.subjectId)}/progression',
    {'level': group.grade, 'do': action, 'on': on, 'back': '${context.nav.now}'},
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final manages = group.allows('ACADEMIC_PROGRAM_MANAGE', subject: item.subjectId);
    final configures =
        manages && context.canAny(const ['ACADEMIC_CATALOG_MANAGE', 'SCHOOL_CONFIGURE']);
    final tabs = {
      '': t('Chapters', 'Chapitres'),
      'students': t('Students', 'Élèves'),
      if (logs) 'logbook': t('Logbook', 'Cahier de textes'),
    };
    final tab = tabs.containsKey(bench.tab) ? bench.tab : '';
    return Inspector(
      title: catalogLabel(item.title, lang.code),
      subtitle: Text(
        [
          if (item.instructors.isEmpty)
            t('No teacher yet', 'Pas encore d’enseignant')
          else
            item.instructors,
          if (item.category.isNotEmpty) catalogLabel(item.category, lang.code),
        ].join(' · '),
      ),
      status: [
        StatusPill(item.optional ? t('Optional', 'Facultative') : t('Required', 'Obligatoire')),
        if (!item.offered) StatusPill(t('Not offered', 'Non proposée'), tone: Tone.warn),
      ],
      onClose: bench.close,
      tabs: TabStrip(value: tab, tabs: tabs, onChanged: bench.show),
      actions: [
        if (configures)
          OutlinedButton(
            onPressed: () => context.nav.go(_setup(context, 'edit')),
            child: Text(t('Subject settings', 'Réglages de la matière')),
          ),
        if (manages)
          AsyncButton(
            label: item.offered
                ? t('Stop offering it', 'Ne plus la proposer')
                : t('Offer it again', 'La proposer à nouveau'),
            onPressed: () => _offer(context),
          ),
      ],
      child: switch (tab) {
        'students' => _Roster(bench, item, chooses: chooses),
        'logbook' => _Log(bench, group, item),
        _ => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.offered) SubjectTeachers(bench, group.id, item.id),
            const SizedBox(height: Gap.md),
            _Chapters(
              item,
              onAdd: configures ? () => context.nav.go(_setup(context, 'add-chapter')) : null,
              onEdit: configures
                  ? (id) => context.nav.go(_setup(context, 'edit-chapter', id))
                  : null,
            ),
          ],
        ),
      },
    );
  }

  Future<void> _offer(BuildContext context) async {
    final t = context.t;
    if (item.offered) {
      final sure = await confirm(
        context,
        title: t('Stop offering this subject here?', 'Ne plus proposer cette matière ici ?'),
        detail: t(
          'Students of this class stop taking it and its coming lessons leave the timetable. '
              'What was already taught and marked is kept.',
          'Les élèves de cette classe cessent de la suivre et ses séances à venir quittent l’emploi du temps. '
              'Ce qui a été enseigné et noté est conservé.',
        ),
        action: t('Stop offering it', 'Ne plus la proposer'),
        danger: true,
      );
      if (!sure || !context.mounted) return;
    }
    final session = context.session;
    await runNow(
      context,
      () => session.run(
        'set-class-subject-offered',
        {
          'classSubjectId': item.id,
          'isOffered': !item.offered,
          'expectedParticipationRevision': item.revision,
        },
        touches: const ['subjects', 'participation', 'timetable', 'assessments'],
      ),
      done: item.offered
          ? t('No longer offered in this class.', 'N’est plus proposée dans cette classe.')
          : t('Offered again in this class.', 'À nouveau proposée dans cette classe.'),
    );
    // A refusal can mean the list on screen is out of date.
    session.touch(const ['participation']);
  }
}

class TaughtChapter {
  TaughtChapter(Json definition, Json? link)
    : id = definition.id,
      title = definition.s('name').trim(),
      sequence = definition.i('sequenceOrder'),
      description = definition.opt('description'),
      hours = definition.n('estimatedHours'),
      status = link?.opt('status') ?? 'not_started';
  final String id, title, status;
  final String? description;
  final num? hours;
  final int sequence;
  bool get hasDescription =>
      description != null && description!.toLowerCase() != title.toLowerCase();
}

class _Chapters extends StatelessWidget {
  const _Chapters(this.item, {this.onAdd, this.onEdit});
  final TeachingSubject item;
  final VoidCallback? onAdd;
  final ValueChanged<String>? onEdit;

  Future<List<TaughtChapter>> _load(Workspace work) async {
    final (chapters, links) = await (
      work.client.subjectMatters.listAll({'subjectId': item.subjectId}),
      work.client.classSubjectMatters.listAll({'classSubjectId': item.id}),
    ).wait;
    final state = {
      for (final link in links)
        if (link['classSubjectId'] == item.id) link['subjectMatterId']: link,
    };
    return [
      for (final chapter in chapters)
        if (chapter['subjectId'] == item.subjectId) TaughtChapter(chapter, state[chapter['id']]),
    ]..sort((a, b) => a.sequence.compareTo(b.sequence));
  }

  @override
  Widget build(BuildContext context) => Reads<List<TaughtChapter>>(
    key: ValueKey(item.id),
    topics: const ['chapters', 'logbook'],
    load: () => _load(context.work),
    builder: (context, chapters) {
      final t = context.t;
      final done = chapters.where((c) => c.status == 'completed').length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Progress(item.percentage),
          const SizedBox(height: Gap.sm),
          Text(
            t(
              '$done of ${chapters.length} chapters finished. Teachers move this forward in the logbook.',
              '$done chapitres terminés sur ${chapters.length}. Les enseignants font avancer ce suivi dans le cahier de textes.',
            ),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Gap.md),
          for (final chapter in chapters)
            Semantics(
              container: true,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: context.ed.line)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TwoLine(
                        chapter.title,
                        [
                          if (chapter.hasDescription) chapter.description!,
                          if (chapter.hours != null)
                            t('${chapter.hours} hours', '${chapter.hours} heures'),
                        ].join(' · '),
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                    switch (chapter.status) {
                      'completed' => StatusPill(t('Finished', 'Terminé'), tone: Tone.ok),
                      'in_progress' => StatusPill(t('In progress', 'En cours'), tone: Tone.info),
                      _ => StatusPill(t('Not started', 'Pas commencé')),
                    },
                    if (onEdit != null)
                      IconButton(
                        tooltip: t('Edit ${chapter.title}', 'Modifier ${chapter.title}'),
                        iconSize: 18,
                        onPressed: () => onEdit!(chapter.id),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                  ],
                ),
              ),
            ),
          if (chapters.isEmpty)
            Text(
              t(
                'No chapter has been set for this subject.',
                'Aucun chapitre défini pour cette matière.',
              ),
              style: context.type.bodySmall,
            ),
          if (onAdd != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: Text(t('Add a chapter', 'Ajouter un chapitre')),
              ),
            ),
        ],
      );
    },
  );
}

typedef _Attending = ({bool known, List<Json> students});

class _Roster extends StatelessWidget {
  const _Roster(this.bench, this.item, {required this.chooses});
  final Bench bench;
  final TeachingSubject item;
  final bool chooses;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final today = schoolToday(work);
    final day = isDay(bench.term ?? '') ? bench.term! : today;
    return Reads<_Attending>(
      key: ValueKey((item.id, day)),
      topics: const ['participation', 'students'],
      load: () async {
        final data = await work.client.getClassSubjectRoster({
          'classSubjectId': item.id,
          'at': day == today
              ? now().toUtc().toIso8601String()
              : schoolInstant(work, day, '12:00').toIso8601String(),
        });
        return (
          known: data['basis'] != 'unavailable',
          students: data.list('students')..sort((a, b) => personName(a).compareTo(personName(b))),
        );
      },
      builder: (context, found) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                day == today
                    ? t('${found.students.length} today', '${found.students.length} aujourd’hui')
                    : t(
                        '${found.students.length} on ${context.lang.date(day, utc: true)}',
                        '${found.students.length} le ${context.lang.date(day, utc: true)}',
                      ),
                style: context.type.titleSmall,
              ),
              DateButton(
                label: t('Another day', 'Un autre jour'),
                first: work.year?.day('startDate'),
                last: work.year?.day('endDate') ?? today,
                onPicked: (value) => bench.setTerm(value == today ? null : value),
              ),
              if (day != today)
                TextButton(
                  onPressed: () => bench.setTerm(null),
                  child: Text(t('Back to today', 'Revenir à aujourd’hui')),
                ),
              if (chooses)
                FilledButton.tonal(
                  onPressed: () => bench.act('choose'),
                  child: Text(t('Change who takes it', 'Changer les élèves inscrits')),
                ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          if (!found.known)
            Notice(
              t(
                'The list for that day was not recorded.',
                'La liste de cette journée n’a pas été enregistrée.',
              ),
              tone: Tone.warn,
            )
          else if (found.students.isEmpty)
            Text(t('Nobody takes this subject.', 'Aucun élève ne suit cette matière.')),
          for (final student in found.students) PersonLink(student, kind: 'student'),
        ],
      ),
    );
  }
}

/// Picks classmates, then says for which terms they take the subject.
class _Choosers extends StatefulWidget {
  const _Choosers(this.bench, this.classId, this.item);
  final Bench bench;
  final String classId;
  final TeachingSubject item;

  @override
  State<_Choosers> createState() => _ChoosersState();
}

class _ChoosersState extends State<_Choosers> with LevitStateMixin {
  late final _picked = own(LxVar<Set<String>>(const {}, isSensitive: true));
  late final _chosen = own(LxVar<List<Json>?>(null, isSensitive: true));

  Future<List<Json>> _mates(Workspace work) async {
    final now = clock().toUtc();
    final rows = await work.client.enrollments.listAll({
      'classGroupId': widget.classId,
      'academicYearId': work.yearId,
      'status': 'active',
    });
    final placed = {
      for (final row in rows)
        if (row['classGroupId'] == widget.classId &&
            (row['endedAt'] == null || row.at('endedAt')!.isAfter(now)))
          row.s('studentId'): row.id,
    };
    if (placed.isEmpty) return const [];
    final people = await work.client.students.listAll({
      'schoolId': work.schoolId,
      'id': {r'$in': placed.keys.toList()},
    });
    return [
      for (final person in people)
        if (placed[person.id] case final enrollment?) {...person, 'enrollmentId': enrollment},
    ]..sort((a, b) => personName(a).compareTo(personName(b)));
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    if (_chosen() case final chosen?) {
      return SubjectChoices(
        students: chosen,
        classId: widget.classId,
        only: widget.item.id,
        onClose: widget.bench.endAction,
      );
    }
    final picked = _picked();
    return Inspector(
      title: t('Who does this concern?', 'Quels élèves sont concernés ?'),
      subtitle: Text(catalogLabel(widget.item.title, context.lang.code)),
      onClose: widget.bench.endAction,
      child: Reads<List<Json>>(
        load: () => _mates(context.work),
        builder: (context, mates) => LWatch(() {
          final chosen = _picked();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                tristate: true,
                title: Text(t('Everyone in the class', 'Toute la classe')),
                value: chosen.isEmpty
                    ? false
                    : chosen.length == mates.length
                    ? true
                    : null,
                onChanged: (_) => _picked.value = chosen.length == mates.length
                    ? const {}
                    : {for (final mate in mates) mate.id},
              ),
              for (final mate in mates)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(personName(mate)),
                  value: chosen.contains(mate.id),
                  onChanged: (_) => _picked.value = chosen.contains(mate.id)
                      ? ({...chosen}..remove(mate.id))
                      : {...chosen, mate.id},
                ),
              const SizedBox(height: Gap.md),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: picked.isEmpty
                      ? null
                      : () => _chosen.value = [
                          for (final mate in mates)
                            if (chosen.contains(mate.id)) mate,
                        ],
                  child: Text(
                    t('Continue with ${chosen.length}', 'Continuer avec ${chosen.length}'),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  });
}

class _TermOption extends StatelessWidget {
  const _TermOption(this.bench, {this.all = true});
  final Bench bench;
  final bool all;

  @override
  Widget build(BuildContext context) => Segmented<String?>(
    label: context.t('Term', 'Période'),
    value: bench.term,
    options: {
      if (all) null: context.t('Whole year', 'Toute l’année'),
      for (final p in schoolPeriods(context.work)) p.id: p.s('name'),
    },
    onChanged: bench.setTerm,
  );
}

class _Log extends StatelessWidget {
  const _Log(this.bench, this.group, this.item);
  final Bench bench;
  final ClassContext group;
  final TeachingSubject item;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final term = work.periods.where((p) => p.id == bench.term).firstOrNull;
    final visits = group.allows('TIMETABLE_READ', subject: item.subjectId);
    return Reads<ClassLogbook>(
      key: ValueKey(item.id),
      topics: const ['logbook'],
      load: () => ClassLogbook.read(work, group.id, item.id, item.subjectId),
      builder: (context, book) {
        final entries = [
          for (final entry in book.entries)
            if (dayKey(wallClock(work, DateTime.parse(entry.lesson.s('startsAt')))) case final day
                when term == null ||
                    day.compareTo(term.day('startDate')) >= 0 &&
                        day.compareTo(term.day('endDate')) <= 0)
              (day, entry),
        ];
        final written = entries.where((e) => e.$2.filled).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (work.periods.isNotEmpty) _TermOption(bench),
                OutlinedButton.icon(
                  onPressed: () => bench.act('print'),
                  icon: const Icon(Icons.print_outlined, size: 18),
                  label: Text(t('Print', 'Imprimer')),
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Text(
              t(
                '$written of ${entries.length} lessons written up',
                '$written séances renseignées sur ${entries.length}',
              ),
              style: context.type.bodySmall,
            ),
            for (final (day, entry) in entries)
              Container(
                padding: const EdgeInsets.symmetric(vertical: Gap.md),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: context.ed.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(context.lang.longDay(day), style: context.type.titleSmall),
                        ),
                        if (visits)
                          TextButton(
                            onPressed: () => context.nav.open(
                              '/classes/${Uri.encodeComponent(group.id)}/timetable/${Uri.encodeComponent(entry.id)}/logbook',
                              {'week': day},
                            ),
                            child: Text(t('Open the lesson', 'Ouvrir la séance')),
                          ),
                      ],
                    ),
                    LogText(entry),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PrintLog extends StatelessWidget {
  const _PrintLog(this.bench, this.group, this.item);
  final Bench bench;
  final ClassContext group;
  final TeachingSubject item;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final term = context.work.periods.where((p) => p.id == bench.term).firstOrNull;
    return DocumentPanel(
      bench,
      template: 'logbook.v1',
      source: group.id,
      classId: group.id,
      periodId: term?.id,
      classSubjectId: item.id,
      ready: term != null,
      name: '${group.name} ${item.title}',
      detail: term == null ? t('Choose a term first.', 'Choisissez d’abord une période.') : null,
      lead: Padding(
        padding: const EdgeInsets.only(top: Gap.sm),
        child: Align(alignment: Alignment.centerLeft, child: _TermOption(bench, all: false)),
      ),
    );
  }
}
