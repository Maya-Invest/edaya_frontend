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
import '../setup/week_grid.dart' show slotName;
import '../shared/list_bench.dart';
import 'planner.dart';

/// Makes the timetables of many classes at once.
class PlannerPage extends StatelessWidget {
  const PlannerPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<Planner>.put(
    () => Planner(context.session),
    builder: (context, planner) => BenchScope(
      base: '/configuration/tools/timetables',
      builder: (context, bench) => _Page(bench, planner),
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page(this.bench, this.planner);
  final Bench bench;
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final title = t('Make timetables', 'Créer les emplois du temps');
    final data = planner.data;
    if (data == null) {
      final error = planner.failure;
      return Workbench(
        title: title,
        body: error == null
            ? const LoadingState()
            : FailedState(message: describeRead(error, t), retry: planner.load),
      );
    }
    if (data.classes.isEmpty) {
      return Workbench(
        title: title,
        body: EmptyState(
          icon: Icons.calendar_month_outlined,
          title: t('No class to plan this year', 'Aucune classe à planifier cette année'),
        ),
      );
    }
    final id = bench.selectedId;
    final row = data.classes.where((x) => x.id == id).firstOrNull;
    return Workbench(
      title: title,
      description: planner.report == null
          ? t(
              'Check each class, then let the lessons be placed in the weekly grid.',
              'Vérifiez chaque classe, puis laissez placer les cours dans la grille horaire.',
            )
          : null,
      actions: [
        if (planner.report != null)
          OutlinedButton(
            onPressed: planner.reset,
            child: Text(t('Prepare another run', 'Préparer un autre lancement')),
          )
        else ...[
          OutlinedButton.icon(
            onPressed: planner.elapsed == null ? () => bench.act('settings') : null,
            icon: const Icon(Icons.tune, size: 18),
            label: Text(t('Dates and rules', 'Dates et règles')),
          ),
          FilledButton.icon(
            onPressed: planner.ready ? () => bench.act('review') : null,
            icon: const Icon(Icons.auto_awesome_outlined, size: 18),
            label: Text(t('Review and start', 'Vérifier et lancer')),
          ),
        ],
      ],
      panelWidth: 520,
      onClosePanel: planner.elapsed != null
          ? null
          : bench.action != null
          ? bench.endAction
          : bench.close,
      panel: switch (bench.action) {
        'settings' => _SettingsForm(bench, planner),
        'review' when planner.ready || planner.elapsed != null => _Review(bench, planner),
        _ when row != null => _ClassPanel(bench, planner, row, key: ValueKey(id)),
        _ => null,
      },
      scroll: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Summary(planner),
          const SizedBox(height: Gap.md),
          _Classes(bench, planner),
        ],
      ),
    );
  });
}

/// The run in a sentence, or what it gave.
class _Summary extends StatelessWidget {
  const _Summary(this.planner);
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    if (planner.report case final report?) {
      final groups = report.list('classGroups');
      final lessons = groups.fold(0, (sum, row) => sum + row.list('sessions').length);
      final short = groups.where((row) => row.list('unmetWorkloads').isNotEmpty).length;
      final skipped = report.strings('skippedClassGroupIds').length;
      return Notice(
        [
          lessons == 1
              ? t('1 lesson placed.', '1 cours placé.')
              : t(
                  '${lang.number(lessons)} lessons placed.',
                  '${lang.number(lessons)} cours placés.',
                ),
          if (short > 0)
            short == 1
                ? t('1 class misses some.', 'Il en manque dans 1 classe.')
                : t('$short classes miss some.', 'Il en manque dans $short classes.'),
          if (skipped > 0)
            skipped == 1
                ? t('1 class was left out.', '1 classe a été laissée de côté.')
                : t(
                    '$skipped classes were left out.',
                    '$skipped classes ont été laissées de côté.',
                  ),
          t(
            'Open a class to see its timetable.',
            'Ouvrez une classe pour voir son emploi du temps.',
          ),
        ].join(' '),
        tone: short + skipped > 0 ? Tone.warn : Tone.ok,
        live: true,
      );
    }
    if (planner.slots == 0) {
      return Notice(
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
      );
    }
    final s = planner.settings;
    return Surface(
      child: Text(
        [
          t(
            'From ${lang.date(s.from)} to ${lang.date(s.to)}',
            'Du ${lang.date(s.from)} au ${lang.date(s.to)}',
          ),
          s.mode == 'weekly'
              ? t('the same every week', 'identique chaque semaine')
              : t('free to change week by week', 'libre d’une semaine à l’autre'),
          t('${planner.slots} lesson times a week', '${planner.slots} créneaux par semaine'),
          if (s.first.isNotEmpty)
            t('${s.first.length} filled first', '${s.first.length} remplis en premier'),
        ].join(' · '),
      ),
    );
  });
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
      title: row.s('name'),
      subtitle: Text(
        t(
          '${planner.weekly(row.id)} lessons for ${planner.slots} times a week',
          '${planner.weekly(row.id)} cours pour ${planner.slots} créneaux par semaine',
        ),
      ),
      onClose: bench.close,
      actions: [
        if (context.can('TIMETABLE_READ'))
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
            Align(alignment: AlignmentDirectional.centerStart, child: _Result(planner, row.id)),
            if (missing.isNotEmpty) ...[
              SectionTitle(t('Lessons that did not fit', 'Cours non placés')),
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
          ] else if (subjects.isEmpty)
            EmptyState(title: t('No subject is taught here', 'Aucune matière enseignée ici'))
          else ...[
            Text(
              t(
                'Numbers typed here apply to this run only. An empty box keeps the usual number.',
                'Les nombres saisis ici ne valent que pour ce lancement. Une case vide garde le nombre habituel.',
              ),
              style: context.type.bodySmall,
            ),
            const SizedBox(height: Gap.md),
            _LoadHeads(),
            for (final subject in subjects)
              _LoadRow(planner, subject, names[subject.id]!, key: ValueKey(subject.id)),
          ],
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

class _LoadHeads extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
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
            Row(
              children: [
                Expanded(
                  child: TwoLine(
                    widget.name,
                    subject.opt('teacher') ?? t('No teacher yet', 'Sans enseignant'),
                  ),
                ),
                for (final MapEntry(key: load, value: field) in _fields.entries)
                  Padding(
                    padding: const EdgeInsets.only(left: Gap.sm),
                    child: SizedBox(
                      width: _boxWidth,
                      child: Semantics(
                        label: '${widget.name}, ${_loadName(load, t)}',
                        child: TextField(
                          controller: field,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(3),
                          ],
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: '${widget.planner.usual(subject, load) ?? '—'}',
                          ),
                          onChanged: (text) => widget.planner.type(subject.id, load, text),
                        ),
                      ),
                    ),
                  ),
              ],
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

class _SettingsForm extends StatelessWidget {
  const _SettingsForm(this.bench, this.planner);
  final Bench bench;
  final Planner planner;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final now = planner.settings;
    final terms = planner.periods;
    final slots = {for (final slot in planner.data!.periods) slot.id: slot};
    // A term chosen here fills the dates. Typed dates make it "other dates".
    String span(Json term) => '${term.day('startDate')}/${term.day('endDate')}';
    final spans = {
      '${planner.yearStart}/${planner.yearEnd}': t('The whole year', 'Toute l’année'),
      for (final term in terms) span(term): term.s('name'),
      '': t('Other dates', 'Autres dates'),
    };
    final current = '${now.from}/${now.to}';
    return FormPanel.on(
      bench,
      title: t('Dates and rules', 'Dates et règles'),
      submit: t('Apply', 'Appliquer'),
      subtitle: Text(t('For this run only', 'Pour ce lancement seulement')),
      items: [
        ChoiceItem(
          'span',
          t('Lessons to place', 'Cours à placer'),
          initial: spans.containsKey(current) ? current : '',
          options: spans,
        ),
        for (final (name, label, initial) in [
          ('from', t('From', 'Du'), now.from),
          ('to', t('To', 'Au'), now.to),
        ])
          DateItem(
            name,
            label,
            initial: initial,
            first: planner.yearStart,
            last: planner.yearEnd,
            when: (values) => values.s('span').isEmpty,
          ),
        ChoiceItem(
          'mode',
          t('Pattern', 'Rythme'),
          initial: now.mode,
          options: {
            'weekly': t('The same every week', 'Identique chaque semaine'),
            'free': t('Free to change week by week', 'Libre d’une semaine à l’autre'),
          },
        ),
        for (final rule in Planner.rules)
          ToggleItem(rule.name, t(rule.label.$1, rule.label.$2), initial: now.rules.contains(rule)),
        TextItem(
          'gap',
          t('Days between two lessons of a subject', 'Jours entre deux cours d’une matière'),
          initial: '${now.gap}',
          kind: TextInputType.number,
          check: (text) {
            final value = int.tryParse(text.trim());
            return value != null && value >= 0 && value <= 6
                ? null
                : t('Enter a number from 0 to 6.', 'Saisissez un nombre de 0 à 6.');
          },
        ),
        CustomItem(
          'first',
          t('Times to fill first', 'Créneaux à remplir en premier'),
          initial: now.first.toSet(),
          help: t(
            'Leave them all empty when none matters more.',
            'Laissez tout vide si aucun n’est préférable.',
          ),
          builder: (context, value, onChanged, _) {
            final chosen = Set<String>.from(value as Set? ?? const {});
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Gap.sm,
                  children: [
                    TextButton(
                      onPressed: () => onChanged({
                        for (final slot in slots.values)
                          if (slot.s('startTime').compareTo('12:00') < 0) slot.id,
                      }),
                      child: Text(t('All mornings', 'Tous les matins')),
                    ),
                    if (chosen.isNotEmpty)
                      TextButton(
                        onPressed: () => onChanged(<String>{}),
                        child: Text(t('Clear all', 'Tout effacer')),
                      ),
                  ],
                ),
                Checklist(
                  options: {
                    for (final slot in slots.values)
                      slot.id:
                          '${slot.s('startTime')} – ${slot.s('endTime')} · ${slotName(slot.s('name'), t)}',
                  },
                  value: chosen,
                  groupOf: (id) => weekdayName(slots[id]!.s('dayOfWeek'), t),
                  onChanged: onChanged,
                ),
              ],
            );
          },
        ),
        if (context.can('SCHOOL_LIFECYCLE_MANAGE'))
          ViewItem(
            (context, _) => PanelLink(
              icon: Icons.tune,
              label: t('The school’s usual rules', 'Les règles habituelles de l’école'),
              detail: t(
                'Change what every new run starts from',
                'Modifier le point de départ de chaque lancement',
              ),
              onTap: () => context.nav.open('/configuration/school', {'do': 'timetable'}),
            ),
          ),
      ],
      onSubmit: (values) async {
        final chosen = values.s('span').split('/');
        final from = chosen.length == 2 ? chosen.first : values.s('from');
        final to = chosen.length == 2 ? chosen.last : values.s('to');
        if (from.compareTo(to) > 0) {
          throw Refusal(
            t('The last day comes before the first.', 'Le dernier jour précède le premier.'),
          );
        }
        final first = Set<String>.from(values['first'] as Set? ?? const {});
        planner.set(
          RunSettings(
            from: from,
            to: to,
            mode: values.s('mode'),
            gap: values.i('gap'),
            rules: {
              for (final rule in Planner.rules)
                if (values[rule.name] == true) rule,
            },
            first: [
              for (final id in slots.keys)
                if (first.contains(id)) id,
            ],
          ),
        );
      },
    );
  });
}

class _Review extends StatelessWidget {
  const _Review(this.bench, this.planner);
  final Bench bench;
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
    return Inspector(
      title: t('Start the timetables', 'Lancer les emplois du temps'),
      onClose: elapsed == null ? bench.endAction : () {},
      actions: [
        AsyncButton(
          label: taken.length == 1
              ? t('Make 1 timetable', 'Créer 1 emploi du temps')
              : t('Make ${taken.length} timetables', 'Créer ${taken.length} emplois du temps'),
          primary: true,
          onPressed: elapsed != null
              ? null
              : () async {
                  final done = await runNow(
                    context,
                    () => planner.run(t),
                    done: t('Timetables made', 'Emplois du temps créés'),
                  );
                  if (done) bench.endAction();
                },
        ),
        TextButton(
          onPressed: elapsed == null ? bench.endAction : null,
          child: Text(t('Back', 'Retour')),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (elapsed != null) ...[
            LinearProgressIndicator(semanticsLabel: t('Working', 'En cours')),
            const SizedBox(height: 6),
            Text(
              t(
                'Placing the lessons… $elapsed s. Stay on this page.',
                'Placement des cours… $elapsed s. Restez sur cette page.',
              ),
            ),
            const SizedBox(height: Gap.md),
          ],
          Facts([
            (t('Dates', 'Dates'), '${lang.date(settings.from)} – ${lang.date(settings.to)}'),
            (
              t('Pattern', 'Rythme'),
              settings.mode == 'weekly'
                  ? t('The same every week', 'Identique chaque semaine')
                  : t('Free to change week by week', 'Libre d’une semaine à l’autre'),
            ),
            (t('Classes', 'Classes'), taken.map((row) => row.s('name')).join(', ')),
          ]),
          const SizedBox(height: Gap.md),
          Notice(
            t(
              'Lessons made automatically before and still to come in these dates may be replaced. Lessons added by hand, held or cancelled stay.',
              'Les cours créés automatiquement et encore à venir à ces dates peuvent être remplacés. Les cours ajoutés à la main, tenus ou annulés restent.',
            ),
          ),
          for (final (count, text) in [
            (
              over,
              over == 1
                  ? t(
                      '1 class asks for more lessons than the week holds.',
                      '1 classe demande plus de cours que la semaine n’en contient.',
                    )
                  : t(
                      '$over classes ask for more lessons than the week holds.',
                      '$over classes demandent plus de cours que la semaine n’en contient.',
                    ),
            ),
            (
              unset,
              unset == 1
                  ? t(
                      '1 subject has no number of lessons a week.',
                      '1 matière n’a pas de nombre de cours par semaine.',
                    )
                  : t(
                      '$unset subjects have no number of lessons a week.',
                      '$unset matières n’ont pas de nombre de cours par semaine.',
                    ),
            ),
            (
              teacherless,
              teacherless == 1
                  ? t('1 subject has no teacher.', '1 matière n’a pas d’enseignant.')
                  : t(
                      '$teacherless subjects have no teacher.',
                      '$teacherless matières n’ont pas d’enseignant.',
                    ),
            ),
          ])
            if (count > 0) ...[const SizedBox(height: Gap.sm), Notice(text, tone: Tone.warn)],
        ],
      ),
    );
  });
}
