import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/class_context.dart' show catalogLabel;
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../setup/school.dart' show ScheduleRule;
import '../shared/list_bench.dart';
import '../shared/steps.dart';
import 'planner.dart';

const _base = '/configuration/tools/timetables';

/// Makes the timetables of many classes at once, one decision at a time.
class PlannerPage extends StatelessWidget {
  const PlannerPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<Planner>.put(
    () => Planner(context.session),
    builder: (context, planner) =>
        BenchScope(base: _base, builder: (context, bench) => _Page(bench, planner)),
  );
}

/// The page of the step the address names.
class _Page extends StatelessWidget {
  const _Page(this.bench, this.planner);
  final Bench bench;
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final data = planner.data;
    if (data == null || data.classes.isEmpty) {
      final error = planner.failure;
      return Workbench(
        title: _title(t),
        body: data != null
            ? EmptyState(
                icon: Icons.calendar_month_outlined,
                title: t('No class to plan this year', 'Aucune classe à planifier cette année'),
              )
            : error == null
            ? const LoadingState()
            : FailedState(message: describeRead(error, t), retry: planner.load),
      );
    }
    if (planner.report != null) return _ResultStep(bench, planner);
    if (planner.elapsed != null) return _ReviewStep(planner);
    return switch (bench.query['step']) {
      'dates' when planner.ready => _DatesStep(planner),
      'rules' when planner.ready && planner.dated => _RulesStep(planner),
      'review' when planner.ready && planner.dated => _ReviewStep(planner),
      _ => _ClassesStep(bench, planner),
    };
  });
}

String _title(Translate t) => t('Make timetables', 'Créer les emplois du temps');

void _go(BuildContext context, [String? step]) => context.nav.open(_base, {'step': step});

/// The six steps. An earlier or a ready one opens from here.
List<FlowStep> _steps(BuildContext context, Planner planner) {
  final t = context.t;
  final free = planner.elapsed == null && planner.report == null;
  VoidCallback? to(String? step, {bool when = true}) =>
      free && when ? () => _go(context, step) : null;
  final dated = planner.ready && planner.dated;
  return [
    (label: t('Classes', 'Classes'), onTap: to(null)),
    (label: t('Dates', 'Dates'), onTap: to('dates', when: planner.ready)),
    (label: t('Rules', 'Règles'), onTap: to('rules', when: dated)),
    (label: t('Review', 'Relecture'), onTap: to('review', when: dated)),
    (label: t('Proposal', 'Proposition'), onTap: null),
    (label: t('Result', 'Résultat'), onTap: null),
  ];
}

class _ClassesStep extends StatelessWidget {
  const _ClassesStep(this.bench, this.planner);
  final Bench bench;
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final id = bench.selectedId;
    final row = planner.data!.classes.where((x) => x.id == id).firstOrNull;
    final taken = planner.taken;
    final wrong = taken.where((id) => planner.gaps(id).wrong > 0).length;
    return StepPage(
      title: _title(t),
      steps: _steps(context, planner),
      at: 0,
      question: t(
        'Which classes need a timetable?',
        'Quelles classes ont besoin d’un emploi du temps ?',
      ),
      help: t(
        'Untick those to leave alone. Open a class to see its subjects and change how many lessons each one gets.',
        'Décochez celles à laisser telles quelles. Ouvrez une classe pour voir ses matières et changer leur nombre de cours.',
      ),
      why: planner.slots == 0
          ? null
          : taken.isEmpty
          ? t('Tick at least one class.', 'Cochez au moins une classe.')
          : wrong > 0
          ? wrong == 1
                ? t('1 class has numbers to correct.', '1 classe a des nombres à corriger.')
                : t(
                    '$wrong classes have numbers to correct.',
                    '$wrong classes ont des nombres à corriger.',
                  )
          : taken.length == 1
          ? t('1 class chosen', '1 classe choisie')
          : t('${taken.length} classes chosen', '${taken.length} classes choisies'),
      next: [
        FilledButton(
          onPressed: planner.ready ? () => _go(context, 'dates') : null,
          child: Text(t('Continue', 'Continuer')),
        ),
      ],
      onClosePanel: bench.close,
      panel: row == null ? null : _ClassPanel(bench, planner, row, key: ValueKey(id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (planner.slots == 0) ...[
            Notice(
              t(
                'The weekly grid of this year has no lesson time. Add some first.',
                'La grille horaire de cette année n’a aucun créneau de cours. Ajoutez-en d’abord.',
              ),
              tone: Tone.warn,
              action: context.can('SCHOOL_STRUCTURE_READ')
                  ? TextButton(
                      onPressed: () => context.nav.open('/configuration/period-grid'),
                      child: Text(t('Open the grid', 'Ouvrir la grille')),
                    )
                  : null,
            ),
            const SizedBox(height: Gap.md),
          ],
          _Classes(bench, planner),
        ],
      ),
    );
  });
}

/// The spans the school year offers: the year itself, then its terms.
Map<String, (String, String?)> _spans(BuildContext context, Planner planner) {
  final t = context.t;
  final lang = context.lang;
  String days(String from, String to) => '${lang.date(from)} – ${lang.date(to)}';
  return {
    '${planner.yearStart}/${planner.yearEnd}': (
      t('The whole year', 'Toute l’année'),
      days(planner.yearStart, planner.yearEnd),
    ),
    for (final term in planner.periods)
      '${term.day('startDate')}/${term.day('endDate')}': (
        term.s('name'),
        days(term.day('startDate'), term.day('endDate')),
      ),
  };
}

class _DatesStep extends StatefulWidget {
  const _DatesStep(this.planner);
  final Planner planner;

  @override
  State<_DatesStep> createState() => _DatesStepState();
}

class _DatesStepState extends State<_DatesStep> with LevitStateMixin {
  late final _other = own(false.lx);

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final planner = widget.planner;
    final now = planner.settings;
    final spans = _spans(context, planner);
    final current = '${now.from}/${now.to}';
    final other = _other() || !spans.containsKey(current);
    return StepPage(
      title: _title(t),
      steps: _steps(context, planner),
      at: 1,
      question: t('For which dates?', 'Pour quelles dates ?'),
      help: t(
        'Lessons made automatically before and still to come in these dates may be replaced. Lessons added by hand, held or cancelled stay.',
        'Les cours créés automatiquement et encore à venir à ces dates peuvent être remplacés. Les cours ajoutés à la main, tenus ou annulés restent.',
      ),
      back: () => _go(context),
      why: planner.dated
          ? null
          : t(
              'Enter two days of the school year, in order.',
              'Saisissez deux jours de l’année scolaire, dans l’ordre.',
            ),
      next: [
        FilledButton(
          onPressed: planner.dated ? () => _go(context, 'rules') : null,
          child: Text(t('Continue', 'Continuer')),
        ),
      ],
      child: Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChoiceRows<String>(
              value: other ? '' : current,
              options: {...spans, '': (t('Other dates', 'Autres dates'), null)},
              onChanged: (value) {
                _other.value = value.isEmpty;
                if (value.isEmpty) return;
                final [from, to] = value.split('/');
                planner.set(planner.settings.copy(from: from, to: to));
              },
            ),
            if (other)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 32, top: Gap.sm),
                child: Wrap(
                  spacing: Gap.lg,
                  runSpacing: Gap.md,
                  children: [
                    for (final (label, value, change) in [
                      (
                        t('From', 'Du'),
                        now.from,
                        (String day) => planner.set(planner.settings.copy(from: day)),
                      ),
                      (
                        t('To', 'Au'),
                        now.to,
                        (String day) => planner.set(planner.settings.copy(to: day)),
                      ),
                    ])
                      SizedBox(
                        width: 200,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(label, style: context.type.labelLarge),
                            const SizedBox(height: 6),
                            Semantics(
                              label: label,
                              child: DateField(
                                value: value,
                                first: planner.yearStart,
                                last: planner.yearEnd,
                                onChanged: change,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  });
}

class _RulesStep extends StatelessWidget {
  const _RulesStep(this.planner);
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final now = planner.settings;
    return StepPage(
      title: _title(t),
      steps: _steps(context, planner),
      at: 2,
      question: t('How should the lessons be placed?', 'Comment placer les cours ?'),
      help: t(
        'These are the school’s usual rules. What you change here applies to this run only.',
        'Ce sont les règles habituelles de l’école. Ce que vous changez ici ne vaut que pour ce lancement.',
      ),
      actions: [
        if (context.can('SCHOOL_LIFECYCLE_MANAGE'))
          OutlinedButton(
            onPressed: () => context.nav.open('/configuration/school', {'do': 'timetable'}),
            child: Text(t('Change the usual rules', 'Modifier les règles habituelles')),
          ),
      ],
      back: () => _go(context, 'dates'),
      next: [
        FilledButton(
          onPressed: () => _go(context, 'review'),
          child: Text(t('Continue', 'Continuer')),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.lg,
        children: [
          TitledCard(
            title: t('From one week to the next', 'D’une semaine à l’autre'),
            child: ChoiceRows<String>(
              value: now.mode,
              options: {
                'weekly': (
                  t('The same every week', 'Identique chaque semaine'),
                  t('Easiest to remember.', 'Le plus facile à retenir.'),
                ),
                'free': (
                  t('Free to change week by week', 'Libre d’une semaine à l’autre'),
                  t(
                    'Fits more lessons around holidays and absences.',
                    'Place plus de cours autour des congés et des absences.',
                  ),
                ),
              },
              onChanged: (mode) => planner.set(planner.settings.copy(mode: mode)),
            ),
          ),
          TitledCard(
            title: t('Rules', 'Règles'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final rule in Planner.rules)
                  MergeSemantics(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Corner.control),
                      onTap: () => _flip(rule),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text(t(rule.label.$1, rule.label.$2))),
                            Switch(value: now.rules.contains(rule), onChanged: (_) => _flip(rule)),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: Gap.sm),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Gap.lg,
                  runSpacing: Gap.sm,
                  children: [
                    Text(
                      t(
                        'Days between two lessons of a subject',
                        'Jours entre deux cours d’une matière',
                      ),
                    ),
                    Segmented<int>(
                      label: t('Days between two lessons', 'Jours entre deux cours'),
                      value: now.gap,
                      options: {for (var n = 0; n <= 6; n++) n: '$n'},
                      onChanged: (gap) => planner.set(planner.settings.copy(gap: gap)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TitledCard(
            title: t('Times to fill first', 'Créneaux à remplir en premier'),
            note: t(
              'Leave them all empty when none matters more.',
              'Laissez tout vide si aucun n’est préférable.',
            ),
            child: _FirstTimes(planner),
          ),
        ],
      ),
    );
  });

  void _flip(ScheduleRule rule) {
    final rules = {...planner.settings.rules};
    if (!rules.remove(rule)) rules.add(rule);
    planner.set(planner.settings.copy(rules: rules));
  }
}

/// The week as a grid whose times can be marked, the way people read it.
class _FirstTimes extends StatelessWidget {
  const _FirstTimes(this.planner);
  final Planner planner;

  static const _day = 84.0, _hour = 108.0;

  /// The words start on the grid's own edge.
  static const _flush = ButtonStyle(
    padding: WidgetStatePropertyAll(EdgeInsetsDirectional.only(end: Gap.sm)),
  );

  void _set(Set<String> chosen) => planner.set(
    planner.settings.copy(
      first: [
        for (final slot in planner.data!.periods)
          if (chosen.contains(slot.id)) slot.id,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final c = context.ed;
    final slots = planner.data!.periods;
    final chosen = planner.settings.first.toSet();
    final days = [
      for (final day in weekdayKeys)
        if (slots.any((slot) => slot['dayOfWeek'] == day)) day,
    ];
    final hours = {for (final slot in slots) (slot.s('startTime'), slot.s('endTime'))}.toList()
      ..sort((a, b) => '${a.$1}${a.$2}'.compareTo('${b.$1}${b.$2}'));
    Widget cell(String day, (String, String) hour) {
      final slot = slots
          .where(
            (s) =>
                s['dayOfWeek'] == day && s.s('startTime') == hour.$1 && s.s('endTime') == hour.$2,
          )
          .firstOrNull;
      if (slot == null) return const SizedBox(width: _day, height: 36);
      final on = chosen.contains(slot.id);
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Semantics(
          checked: on,
          label: '${weekdayName(day, t)} ${hour.$1}',
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _set(on ? ({...chosen}..remove(slot.id)) : {...chosen, slot.id}),
            child: Container(
              width: _day - 4,
              height: 32,
              decoration: BoxDecoration(
                color: on ? c.primary : c.wash,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: on ? c.primary : c.line),
              ),
              child: on
                  ? Icon(Icons.check, size: 16, color: Theme.of(context).colorScheme.onPrimary)
                  : null,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Gap.sm,
          children: [
            TextButton(
              style: _flush,
              onPressed: () => _set({
                for (final slot in slots)
                  if (slot.s('startTime').compareTo('12:00') < 0) slot.id,
              }),
              child: Text(t('All mornings', 'Tous les matins')),
            ),
            if (chosen.isNotEmpty)
              TextButton(
                onPressed: () => _set(const {}),
                child: Text(t('Clear all', 'Tout effacer')),
              ),
          ],
        ),
        const SizedBox(height: Gap.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Row(
                  children: [
                    const SizedBox(width: _hour),
                    for (final day in days)
                      SizedBox(
                        width: _day,
                        child: Text(
                          weekdayName(day, t),
                          textAlign: TextAlign.center,
                          style: context.type.labelSmall,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.xs),
              for (final hour in hours)
                Row(
                  children: [
                    SizedBox(
                      width: _hour,
                      child: Text('${hour.$1} – ${hour.$2}', style: context.type.bodySmall),
                    ),
                    for (final day in days) cell(day, hour),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  });
}

/// `6eme 1 · Anglais, 6eme 2 · Anglais and 4 more.`
String _subjectNames(
  BuildContext context,
  Planner planner,
  List<Json> classes,
  bool Function(Json subject) which,
) {
  final found = [
    for (final row in classes)
      for (final subject in planner.subjectsOf(row.id))
        if (which(subject))
          '${row.s('name')} · ${catalogLabel(subject.s('name'), context.lang.code)}',
  ];
  const shown = 6;
  final names = found.take(shown).join(', ');
  final more = found.length - shown;
  return more > 0 ? context.t('$names and $more more.', '$names et $more autres.') : '$names.';
}

/// Everything decided, each part one press from being changed.
class _ReviewStep extends StatelessWidget {
  const _ReviewStep(this.planner);
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final settings = planner.settings;
    final taken = planner.data!.classes.where((row) => planner.takes(row.id)).toList();
    final elapsed = planner.elapsed;
    var teacherless = 0, unset = 0, over = 0;
    for (final row in taken) {
      final gaps = planner.gaps(row.id);
      teacherless += gaps.teacherless;
      unset += gaps.unset;
      if (gaps.over > 0) over++;
    }
    final change = t('Change', 'Modifier');
    VoidCallback? to([String? step]) => elapsed == null ? () => _go(context, step) : null;
    return StepPage(
      title: _title(t),
      steps: _steps(context, planner),
      at: 3,
      question: elapsed != null
          ? t('Placing the lessons…', 'Placement des cours…')
          : t('Is this right?', 'Est-ce bien cela ?'),
      help: elapsed != null
          ? t('$elapsed s. Stay on this page.', '$elapsed s. Restez sur cette page.')
          : t(
              'You will see the lessons first. Nothing is written until you accept them.',
              'Vous verrez d’abord les cours. Rien n’est enregistré avant votre accord.',
            ),
      back: to('rules'),
      why: planner.stuck
          ? t(
              'Decide first about the subjects named above.',
              'Décidez d’abord pour les matières nommées ci-dessus.',
            )
          : null,
      next: [
        AsyncButton(
          label: taken.length == 1
              ? t('Propose 1 timetable', 'Proposer 1 emploi du temps')
              : t(
                  'Propose ${taken.length} timetables',
                  'Proposer ${taken.length} emplois du temps',
                ),
          primary: true,
          onPressed: elapsed != null || planner.stuck
              ? null
              : () => runNow(
                  context,
                  () => planner.propose(t),
                  done: t('Here is the proposal', 'Voici la proposition'),
                ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.lg,
        children: [
          if (elapsed != null) LinearProgressIndicator(semanticsLabel: t('Working', 'En cours')),
          for (final (count, names, text, who) in [
            (
              over,
              null,
              over == 1
                  ? t(
                      '1 class asks for more lessons than the week holds.',
                      '1 classe demande plus de cours que la semaine n’en contient.',
                    )
                  : t(
                      '$over classes ask for more lessons than the week holds.',
                      '$over classes demandent plus de cours que la semaine n’en contient.',
                    ),
              false,
            ),
            (
              unset,
              [
                _subjectNames(
                  context,
                  planner,
                  taken,
                  (s) => planner.applied(s, Load.weekly) == null,
                ),
                t(
                  'Type one, or 0 to leave them out.',
                  'Saisissez-en un, ou 0 pour les laisser de côté.',
                ),
              ],
              unset == 1
                  ? t(
                      '1 subject has no number of lessons a week.',
                      '1 matière n’a pas de nombre de cours par semaine.',
                    )
                  : t(
                      '$unset subjects have no number of lessons a week.',
                      '$unset matières n’ont pas de nombre de cours par semaine.',
                    ),
              false,
            ),
            (
              teacherless,
              [
                _subjectNames(context, planner, taken, planner.teacherless),
                if (planner.unstaffed)
                  t(
                    'Give them one, type 0 to leave them out, or place them without.',
                    'Affectez-en un, saisissez 0 pour les laisser de côté, ou placez-les sans enseignant.',
                  ),
              ],
              teacherless == 1
                  ? t('1 subject has no teacher.', '1 matière n’a pas d’enseignant.')
                  : t(
                      '$teacherless subjects have no teacher.',
                      '$teacherless matières n’ont pas d’enseignant.',
                    ),
              true,
            ),
          ])
            if (count > 0)
              Notice(
                [text, ...?names].join(' '),
                tone: Tone.warn,
                action: who && planner.unstaffed
                    ? OutlinedButton(
                        onPressed: elapsed != null
                            ? null
                            : () => planner.set(
                                settings.copy(rules: {...settings.rules, ScheduleRule.unassigned}),
                              ),
                        child: Text(t('Place without a teacher', 'Placer sans enseignant')),
                      )
                    : null,
              ),
          TitledCard(
            title: t('Classes', 'Classes'),
            action: change,
            actionLabel: t('Change the classes', 'Modifier les classes'),
            onAction: to(),
            child: Text(taken.map((row) => row.s('name')).join(', ')),
          ),
          TitledCard(
            title: t('Dates', 'Dates'),
            action: change,
            actionLabel: t('Change the dates', 'Modifier les dates'),
            onAction: to('dates'),
            child: Text('${lang.date(settings.from)} – ${lang.date(settings.to)}'),
          ),
          TitledCard(
            title: t('Rules', 'Règles'),
            action: change,
            actionLabel: t('Change the rules', 'Modifier les règles'),
            onAction: to('rules'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                for (final line in [
                  settings.mode == 'weekly'
                      ? t('The same every week', 'Identique chaque semaine')
                      : t('Free to change week by week', 'Libre d’une semaine à l’autre'),
                  for (final rule in Planner.rules)
                    if (settings.rules.contains(rule)) t(rule.label.$1, rule.label.$2),
                  if (settings.gap == 1)
                    t(
                      '1 day between two lessons of a subject',
                      '1 jour entre deux cours d’une matière',
                    )
                  else if (settings.gap > 1)
                    t(
                      '${settings.gap} days between two lessons of a subject',
                      '${settings.gap} jours entre deux cours d’une matière',
                    ),
                  if (settings.first.length == 1)
                    t('1 time filled first', '1 créneau rempli en premier')
                  else if (settings.first.isNotEmpty)
                    t(
                      '${settings.first.length} times filled first',
                      '${settings.first.length} créneaux remplis en premier',
                    ),
                ])
                  Text(line),
              ],
            ),
          ),
        ],
      ),
    );
  });
}

/// The lessons of a proposal to accept, then those that were written.
class _ResultStep extends StatelessWidget {
  const _ResultStep(this.bench, this.planner);
  final Bench bench;
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final report = planner.report!;
    final proposed = planner.proposed;
    final elapsed = planner.elapsed;
    final lessons = report
        .list('classGroups')
        .fold(0, (sum, row) => sum + row.list('sessions').length);
    final short = planner.incomplete.length;
    final skipped = report.strings('skippedClassGroupIds').length;
    final id = bench.selectedId;
    final row = planner.data!.classes.where((x) => x.id == id).firstOrNull;
    final count = lang.number(lessons);
    return StepPage(
      title: _title(t),
      steps: _steps(context, planner),
      at: proposed ? 4 : 5,
      question: elapsed != null
          ? t('Writing the lessons…', 'Enregistrement des cours…')
          : proposed
          ? lessons == 1
                ? t('1 lesson is proposed', '1 cours est proposé')
                : t('$count lessons are proposed', '$count cours sont proposés')
          : lessons == 1
          ? t('1 lesson was placed', '1 cours a été placé')
          : t('$count lessons were placed', '$count cours ont été placés'),
      help: elapsed != null
          ? t('$elapsed s. Stay on this page.', '$elapsed s. Restez sur cette page.')
          : proposed
          ? t(
              'Nothing is written yet. Open a class to read its lessons before you accept.',
              'Rien n’est encore enregistré. Ouvrez une classe pour lire ses cours avant d’accepter.',
            )
          : t(
              'Open a class to see its timetable.',
              'Ouvrez une classe pour voir son emploi du temps.',
            ),
      back: proposed && elapsed == null ? planner.withdraw : null,
      next: [
        if (proposed)
          AsyncButton(
            label: lessons == 1
                ? t('Create this lesson', 'Créer ce cours')
                : t('Create these $count lessons', 'Créer ces $count cours'),
            primary: true,
            onPressed: elapsed != null || lessons == 0 || planner.blocked
                ? null
                : () => runNow(
                    context,
                    () => planner.accept(t),
                    done: t('Timetables made', 'Emplois du temps créés'),
                  ),
          )
        else
          FilledButton(
            onPressed: () {
              planner.reset();
              _go(context);
            },
            child: Text(t('Prepare another run', 'Préparer un autre lancement')),
          ),
      ],
      onClosePanel: bench.close,
      panel: row == null ? null : _ClassPanel(bench, planner, row, key: ValueKey(id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (elapsed != null) ...[
            LinearProgressIndicator(semanticsLabel: t('Working', 'En cours')),
            const SizedBox(height: Gap.md),
          ],
          if (short + skipped > 0) ...[
            Notice(
              [
                if (short > 0)
                  short == 1
                      ? t('1 class misses some lessons.', 'Il manque des cours dans 1 classe.')
                      : t(
                          '$short classes miss some lessons.',
                          'Il manque des cours dans $short classes.',
                        ),
                if (planner.blocked)
                  t(
                    'Your rule asks for every lesson. Go back to change these numbers, or accept that these lessons are missing.',
                    'Votre règle exige tous les cours. Revenez changer ces nombres, ou acceptez que ces cours manquent.',
                  ),
                if (skipped > 0)
                  skipped == 1
                      ? t('1 class was left out.', '1 classe a été laissée de côté.')
                      : t(
                          '$skipped classes were left out.',
                          '$skipped classes ont été laissées de côté.',
                        ),
              ].join(' '),
              tone: Tone.warn,
              live: true,
              action: planner.blocked && elapsed == null
                  ? AsyncButton(
                      label: t('Accept without them', 'Accepter sans ces cours'),
                      onPressed: () => runNow(
                        context,
                        () => planner.waive(t),
                        done: t('You can create the lessons', 'Vous pouvez créer les cours'),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: Gap.md),
          ],
          if (short > 0) ...[
            TitledCard(
              title: t('Lessons that do not fit', 'Cours qui ne rentrent pas'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [for (final line in _missing(context, planner)) Text(line)],
              ),
            ),
            const SizedBox(height: Gap.md),
          ],
          _Classes(bench, planner),
        ],
      ),
    );
  });
}

/// One line for each subject that does not fit: `6eme 1 · Anglais: 2 of 4, 30 weeks`.
List<String> _missing(BuildContext context, Planner planner) {
  final t = context.t;
  final lang = context.lang;
  final classes = {for (final row in planner.data!.classes) row.id: row.s('name')};
  final subjects = {
    for (final row in planner.data!.subjects) row.id: catalogLabel(row.s('name'), lang.code),
  };
  final lines = <String>[];
  for (final group in planner.incomplete) {
    final bySubject = <String, List<Json>>{};
    for (final x in group.list('unmetWorkloads')) {
      bySubject.putIfAbsent(x.s('classSubjectId'), () => []).add(x);
    }
    for (final MapEntry(:key, value: weeks) in bySubject.entries) {
      final what = '${classes[group['classGroupId']] ?? ''} · ${subjects[key] ?? ''}';
      final first = weeks.first;
      final from = lang.date(first.day('weekKey'));
      final placed = first.i('placed'), asked = first.i('required');
      lines.add(
        weeks.length == 1
            ? t(
                '$what: $placed of $asked lessons, week of $from',
                '$what : $placed cours sur $asked, semaine du $from',
              )
            : t(
                '$what: $placed of $asked lessons, ${weeks.length} weeks from $from',
                '$what : $placed cours sur $asked, ${weeks.length} semaines à partir du $from',
              ),
      );
    }
  }
  return lines;
}

/// The first week that has lessons, as `lundi 08:00` and the subject.
List<(String, String)> _firstWeek(BuildContext context, Json result, Map<String, String> names) {
  final work = context.session.desk;
  final lessons = [
    for (final row in result.list('sessions'))
      if (row.at('startsAt') != null) (wallClock(work, row.at('startsAt')!.toUtc()), row),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  if (lessons.isEmpty) return const [];
  final until = addDays(mondayOf(lessons.first.$1), 7);
  return [
    for (final (at, row) in lessons)
      if (at.isBefore(until))
        (
          '${weekdayName(weekdayKeys[at.weekday - 1], context.t)} ${clockText(at.hour * 60 + at.minute)}',
          names[row['classSubjectId']] ?? '',
        ),
  ];
}

class _Classes extends StatelessWidget {
  const _Classes(this.bench, this.planner);
  final Bench bench;
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final done = planner.report != null;
    return RecordList<Json>(
      items: planner.data!.classes,
      idOf: (row) => row.id,
      labelOf: (row) => row.s('name'),
      groupOf: (row) => row.opt('grade') ?? '',
      groupColor: context.ed.primary,
      selectedId: bench.selectedId,
      checked: done || planner.elapsed != null ? null : planner.taken,
      onCheck: done || planner.elapsed != null ? null : planner.take,
      onOpen: (row) => bench.openId(row.id),
      columns: [
        Col(
          label: t('Class', 'Classe'),
          flex: 2,
          cell: (_, row) => TwoLine(row.s('name'), _subjects(planner, row.id, t)),
        ),
        Col(
          label: t('Lessons a week', 'Cours par semaine'),
          width: 150,
          from: 480,
          cell: (_, row) => Cell('${planner.weekly(row.id)} / ${planner.slots}'),
        ),
        Col(
          label: done ? t('Result', 'Résultat') : t('To check', 'À vérifier'),
          flex: 3,
          from: 600,
          cell: (_, row) => done ? _Result(planner, row.id) : _Gaps(planner, row.id),
        ),
      ],
    );
  });

  static String _subjects(Planner planner, String id, Translate t) {
    final n = planner.subjectsOf(id).length;
    return n == 1 ? t('1 subject', '1 matière') : t('$n subjects', '$n matières');
  }
}

class _Gaps extends StatelessWidget {
  const _Gaps(this.planner, this.classId);
  final Planner planner;
  final String classId;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final gaps = planner.gaps(classId);
    final rules = planner.settings.rules;
    final covered =
        rules.contains(ScheduleRule.unassigned) || rules.contains(ScheduleRule.homeroom);
    final pills = [
      if (planner.subjectsOf(classId).isEmpty)
        StatusPill(t('No subject', 'Aucune matière'), tone: Tone.warn),
      if (gaps.wrong > 0)
        StatusPill(t('Numbers to correct', 'Nombres à corriger'), tone: Tone.danger),
      if (gaps.over > 0)
        StatusPill(t('${gaps.over} too many', '${gaps.over} de trop'), tone: Tone.danger),
      if (gaps.unset > 0)
        StatusPill(
          t('${gaps.unset} without a number', '${gaps.unset} sans nombre'),
          tone: Tone.warn,
        ),
      if (gaps.teacherless > 0)
        StatusPill(
          t('${gaps.teacherless} without a teacher', '${gaps.teacherless} sans enseignant'),
          tone: covered ? Tone.neutral : Tone.warn,
        ),
    ];
    if (pills.isEmpty) return StatusPill(t('Ready', 'Prête'), tone: Tone.ok);
    return Wrap(spacing: 6, runSpacing: 4, children: pills);
  });
}

class _Result extends StatelessWidget {
  const _Result(this.planner, this.classId);
  final Planner planner;
  final String classId;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final row = planner.resultOf(classId);
    if (row == null) {
      return StatusPill(
        planner.report!.strings('skippedClassGroupIds').contains(classId)
            ? t('Left out', 'Laissée de côté')
            : t('Not included', 'Non incluse'),
      );
    }
    final lessons = row.list('sessions').length;
    final short = row.list('unmetWorkloads').length;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        StatusPill(
          lessons == 1 ? t('1 lesson', '1 cours') : t('$lessons lessons', '$lessons cours'),
          tone: lessons == 0 ? Tone.warn : Tone.ok,
        ),
        if (short > 0) StatusPill(t('Some missing', 'Incomplet'), tone: Tone.warn),
      ],
    );
  });
}

class _ClassPanel extends StatelessWidget {
  const _ClassPanel(this.bench, this.planner, this.row, {super.key});
  final Bench bench;
  final Planner planner;
  final Json row;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final subjects = planner.subjectsOf(row.id);
    final result = planner.resultOf(row.id);
    final names = {for (final s in subjects) s.id: catalogLabel(s.s('name'), context.lang.code)};
    final missing = result?.list('unmetWorkloads') ?? const <Json>[];
    return Inspector(
      cards: true,
      title: row.s('name'),
      subtitle: Text(
        t(
          '${planner.weekly(row.id)} lessons for ${planner.slots} times a week',
          '${planner.weekly(row.id)} cours pour ${planner.slots} créneaux par semaine',
        ),
      ),
      onClose: bench.close,
      actions: [
        // A proposal is not in the timetable yet.
        if (context.can('TIMETABLE_READ') && !planner.proposed)
          (result == null ? OutlinedButton.new : FilledButton.new)(
            onPressed: () => context.nav.open('/classes/${Uri.encodeComponent(row.id)}/timetable', {
              'week': planner.settings.from,
            }),
            child: Text(t('See the timetable', 'Voir l’emploi du temps')),
          ),
        if (result == null && context.can('CLASS_READ'))
          TextButton(
            onPressed: () => context.nav.open('/classes/${Uri.encodeComponent(row.id)}/teaching'),
            child: Text(t('Subjects and teachers', 'Matières et enseignants')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (planner.report != null) ...[
            SectionCard(
              t('Result', 'Résultat'),
              children: [
                Align(alignment: AlignmentDirectional.centerStart, child: _Result(planner, row.id)),
              ],
            ),
            if (result != null && planner.proposed)
              if (_firstWeek(context, result, names) case final week when week.isNotEmpty)
                SectionCard(t('The first week', 'La première semaine'), children: [Facts(week)]),
            if (missing.isNotEmpty) ...[
              SectionCard(
                t('Lessons that did not fit', 'Cours non placés'),
                children: [
                  Facts([
                    for (final x in missing)
                      (
                        names[x['classSubjectId']] ?? '',
                        t(
                          'week ${x.s('weekKey')}: ${x.i('placed')} of ${x.i('required')}',
                          'semaine ${x.s('weekKey')} : ${x.i('placed')} sur ${x.i('required')}',
                        ),
                      ),
                  ]),
                ],
              ),
            ],
          ] else if (subjects.isEmpty)
            SectionCard(
              null,
              children: [
                EmptyState(title: t('No subject is taught here', 'Aucune matière enseignée ici')),
              ],
            )
          else
            SectionCard(
              t('Lessons a week', 'Cours par semaine'),
              children: [
                Text(
                  t(
                    'Numbers typed here apply to this run only. An empty box keeps the number in grey. 0 leaves a subject out.',
                    'Les nombres saisis ici ne valent que pour ce lancement. Une case vide garde le nombre en gris. 0 laisse la matière de côté.',
                  ),
                  style: context.type.bodySmall,
                ),
                const SizedBox(height: Gap.md),
                _LoadHeads(),
                Ruled(gap: 0, [
                  for (final subject in subjects)
                    _LoadRow(planner, subject, names[subject.id]!, key: ValueKey(subject.id)),
                ]),
              ],
            ),
        ],
      ),
    );
  });
}

String _loadName(Load load, Translate t) => switch (load) {
  Load.weekly => t('A week', 'Par semaine'),
  Load.least => t('In a row, from', 'D’affilée, de'),
  Load.most => t('to', 'à'),
};

const _boxWidth = 84.0;

/// Below this width the numbers go under the name of their subject.
const _sideBySide = 460.0;

class _LoadHeads extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth < _sideBySide || largeText(context)
        ? const SizedBox.shrink()
        : ExcludeSemantics(
            child: Row(
              children: [
                const Spacer(),
                for (final load in Load.values)
                  SizedBox(
                    width: _boxWidth + Gap.sm,
                    child: Padding(
                      padding: const EdgeInsets.only(left: Gap.sm),
                      child: Text(_loadName(load, context.t), style: context.type.labelSmall),
                    ),
                  ),
              ],
            ),
          ),
  );
}

class _LoadRow extends StatefulWidget {
  const _LoadRow(this.planner, this.subject, this.name, {super.key});
  final Planner planner;
  final Json subject;
  final String name;

  @override
  State<_LoadRow> createState() => _LoadRowState();
}

class _LoadRowState extends State<_LoadRow> {
  late final _fields = {
    for (final load in Load.values)
      load: TextEditingController(text: widget.planner.typed(widget.subject.id, load)),
  };

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Widget _number(Load load) => Semantics(
    label: '${widget.name}, ${_loadName(load, context.t)}',
    child: TextField(
      controller: _fields[load],
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        isDense: true,
        hintText: '${widget.planner.usual(widget.subject, load) ?? '—'}',
      ),
      onChanged: (text) => widget.planner.type(widget.subject.id, load, text),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final subject = widget.subject;
    return LWatch(() {
      final ok = widget.planner.fits(subject);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final name = TwoLine(
                  widget.name,
                  subject.opt('teacher') ?? t('No teacher yet', 'Sans enseignant'),
                );
                if (box.maxWidth >= _sideBySide && !largeText(context)) {
                  return Row(
                    children: [
                      Expanded(child: name),
                      for (final load in Load.values)
                        Padding(
                          padding: const EdgeInsets.only(left: Gap.sm),
                          child: SizedBox(width: _boxWidth, child: _number(load)),
                        ),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Gap.sm,
                  children: [
                    name,
                    Row(
                      spacing: Gap.sm,
                      children: [
                        for (final load in Load.values)
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ExcludeSemantics(
                                  child: Text(_loadName(load, t), style: context.type.labelSmall),
                                ),
                                _number(load),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
            if (!ok)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  t(
                    'Use numbers from 1, and a longest run at least as long as the shortest.',
                    'Utilisez des nombres à partir de 1, avec un maximum au moins égal au minimum.',
                  ),
                  style: context.type.bodySmall!.copyWith(color: context.ed.danger),
                ),
              ),
          ],
        ),
      );
    });
  }
}
