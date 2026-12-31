import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/csv.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import 'school_images.dart';
import 'setup_trail.dart';

const _touches = ['school-profile'];

enum _Part {
  identity(['name', 'shortName'], ('Name', 'Nom')),
  contact(
    ['issuingName', 'postalAddress', 'phone', 'email', 'schoolCode'],
    ('On official documents', 'Sur les documents officiels'),
  ),
  place(['city', 'country', 'timeZone', 'financeCurrency'], ('Place and money', 'Lieu et devise'));

  const _Part(this.fields, this.title);
  final List<String> fields;
  final (String, String) title;
}

String _label(String key, Translate t) => switch (key) {
  'name' => t('School name', 'Nom de l’école'),
  'shortName' => t('Short name', 'Nom court'),
  'issuingName' => t('Issuing name', 'Nom de l’émetteur'),
  'postalAddress' => t('Postal address', 'Adresse postale'),
  'phone' => t('Phone', 'Téléphone'),
  'email' => t('Email', 'Courriel'),
  'schoolCode' => t('Official school code', 'Code officiel de l’établissement'),
  'city' => t('City', 'Ville'),
  'country' => t('Country', 'Pays'),
  'timeZone' => t('Time zone', 'Fuseau horaire'),
  _ => t('Currency', 'Devise'),
};

/// How lessons may be placed, for people and for automatic timetables.
enum ScheduleRule {
  conflicts('enforceScheduleConflicts', false, (
    'Refuse lessons that clash',
    'Refuser les cours qui se chevauchent',
  )),
  workload('timetableEnforceWorkloadFulfillment', true, (
    'Every subject must get all its lessons',
    'Chaque matière doit recevoir tous ses cours',
  )),
  breaks('timetableExcludeBreakSlots', true, ('Keep breaks free', 'Laisser les pauses libres')),
  unassigned('timetableAllowUnassignedTeacherPlacements', false, (
    'Place lessons without a teacher yet',
    'Placer aussi les cours sans enseignant',
  )),
  homeroom('timetableUseHomeroomTeacherFallback', false, (
    'Use the class teacher when nobody is assigned',
    'Prendre le professeur principal si personne n’est affecté',
  ));

  const ScheduleRule(this.key, this.initial, this.label);
  final String key;
  final bool initial;
  final (String, String) label;

  bool of(Json school) => school[key] as bool? ?? initial;
}

const _periods = 'timetablePreferredPeriodDefinitionIds';

class SchoolPage extends StatelessWidget {
  const SchoolPage({super.key});

  @override
  Widget build(BuildContext context) => BenchScope(
    base: '/configuration/school',
    builder: (context, bench) {
      final t = context.t;
      final work = context.work;
      final edits = work.can('SCHOOL_LIFECYCLE_MANAGE');
      final title = t('School profile', 'Fiche de l’école');
      return Reads<Json>(
        topics: _touches,
        load: () => work.client.schools.get(work.schoolId),
        waiting: Workbench(title: title, above: const SetupTrail(), body: const LoadingState()),
        builder: (context, school) {
          final part = _Part.values.where((p) => p.name == bench.action).firstOrNull;
          return Workbench(
            title: title,
            above: const SetupTrail(),
            actions: [
              OutlinedButton.icon(
                onPressed: () => downloadCsv('school-settings.csv', [
                  [t('Setting', 'Réglage'), t('Value', 'Valeur')],
                  for (final part in _Part.values)
                    for (final key in part.fields) [_label(key, t), school.s(key)],
                ]),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(t('Export', 'Exporter')),
              ),
            ],
            scroll: true,
            panelWidth: 480,
            onClosePanel: bench.endAction,
            panel: !edits
                ? null
                : part != null
                ? _form(context, bench, school, part)
                : bench.action == 'timetable'
                ? _TimetableForm(bench, school)
                : null,
            body: LayoutBuilder(
              builder: (context, box) {
                final two = box.maxWidth > 860;
                Widget card(String title, Widget child, [String? action]) => Padding(
                  padding: const EdgeInsets.only(bottom: Gap.lg),
                  child: Surface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(title, style: context.type.titleMedium)),
                            if (edits && action != null)
                              TextButton(
                                onPressed: () => bench.act(action),
                                child: Text(
                                  t('Edit', 'Modifier'),
                                  semanticsLabel: t('Edit: $title', 'Modifier : $title'),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: Gap.sm),
                        child,
                      ],
                    ),
                  ),
                );
                final facts = [
                  for (final part in _Part.values)
                    card(
                      t(part.title.$1, part.title.$2),
                      Facts([
                        for (final key in part.fields)
                          (_label(key, t), school.opt(key) ?? t('Not given', 'Non renseigné')),
                      ]),
                      part.name,
                    ),
                ];
                final others = [
                  card(t('Images', 'Images'), SchoolImages(school, edits: edits)),
                  card(
                    t('Timetable rules', 'Règles d’emploi du temps'),
                    _TimetableFacts(school),
                    'timetable',
                  ),
                ];
                if (!two) return Column(children: [...facts, ...others]);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(children: facts)),
                    const SizedBox(width: Gap.lg),
                    Expanded(child: Column(children: others)),
                  ],
                );
              },
            ),
          );
        },
      );
    },
  );

  Widget _form(BuildContext context, Bench bench, Json school, _Part part) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    const needed = {'name', 'shortName', 'timeZone'};
    return FormPanel.on(
      bench,
      key: ValueKey(part),
      title: t(part.title.$1, part.title.$2),
      submit: t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: false,
      items: [
        for (final key in part.fields)
          TextItem(
            key,
            _label(key, t),
            initial: school.s(key),
            required: needed.contains(key),
            max: switch (key) {
              'financeCurrency' => 3,
              'shortName' => 32,
              _ => null,
            },
            lines: key == 'postalAddress' ? 3 : 1,
            kind: switch (key) {
              'email' => TextInputType.emailAddress,
              'phone' => TextInputType.phone,
              _ => TextInputType.text,
            },
            hint: switch (key) {
              'timeZone' => 'Africa/Abidjan',
              'financeCurrency' => 'XOF',
              _ => null,
            },
            help: switch (key) {
              'issuingName' => t(
                'The name shown on official documents.',
                'Le nom affiché sur les documents officiels.',
              ),
              'schoolCode' => t(
                'The number given by the authorities, if any.',
                'Le numéro attribué par les autorités, s’il existe.',
              ),
              'timeZone' => t(
                'Every lesson and deadline follows this time zone.',
                'Tous les cours et échéances suivent ce fuseau.',
              ),
              'financeCurrency' => t(
                'Three letters. It cannot change once money has been recorded.',
                'Trois lettres. Elle ne peut plus changer dès qu’une opération est enregistrée.',
              ),
              _ => null,
            },
            check: switch (key) {
              'financeCurrency' =>
                (text) => text.trim().isEmpty || RegExp(r'^[a-zA-Z]{3}$').hasMatch(text.trim())
                    ? null
                    : t('Use the three-letter code.', 'Utilisez le code à trois lettres.'),
              'email' =>
                (text) => text.trim().isEmpty || RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(text.trim())
                    ? null
                    : t('Check this address.', 'Vérifiez cette adresse.'),
              _ => null,
            },
          ),
      ],
      onSubmit: (values) async {
        await session.run('update-school-configuration', {
          'schoolId': work.schoolId,
          for (final key in part.fields)
            key: key == 'financeCurrency' ? values.opt(key)?.toUpperCase() : values.opt(key),
        }, touches: _touches);
        await session.refreshSchool();
      },
    );
  }
}

class _TimetableFacts extends StatelessWidget {
  const _TimetableFacts(this.school);
  final Json school;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Facts([
      for (final rule in ScheduleRule.values)
        (t(rule.label.$1, rule.label.$2), rule.of(school) ? t('Yes', 'Oui') : t('No', 'Non')),
      (
        t('Lessons of a subject in a row', 'Cours consécutifs d’une matière'),
        t(
          '${school.n('timetableMinPeriodSpan') ?? 1} to ${school.n('timetableMaxPeriodSpan') ?? 1}',
          '${school.n('timetableMinPeriodSpan') ?? 1} à ${school.n('timetableMaxPeriodSpan') ?? 1}',
        ),
      ),
      (
        t('Days between two of them', 'Jours entre deux séances'),
        '${school.n('timetableMinDayGapSameSubject') ?? 1}',
      ),
      (
        t('Preferred times', 'Créneaux préférés'),
        switch ((school[_periods] as List? ?? const []).length) {
          0 => t('None', 'Aucun'),
          final n => '$n',
        },
      ),
    ], labelWidth: 260);
  }
}

class _TimetableForm extends StatelessWidget {
  const _TimetableForm(this.bench, this.school);
  final Bench bench;
  final Json school;

  @override
  Widget build(BuildContext context) => FormRead<List<Json>>(
    bench,
    load: () {
      final work = context.work;
      return work.client.periodDefinitions.listAll({'schoolId': work.schoolId});
    },
    builder: (context, slots) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      final years = {for (final y in work.catalog.list('years')) y.id: y.s('name')};
      final held = (school[_periods] as List? ?? const []).cast<String>();
      slots.sort((a, b) {
        final year = '${years[b['academicYearId']]}'.compareTo('${years[a['academicYearId']]}');
        if (year != 0) return year;
        final day = weekdayKeys
            .indexOf(a.s('dayOfWeek'))
            .compareTo(weekdayKeys.indexOf(b.s('dayOfWeek')));
        return day != 0 ? day : a.s('startTime').compareTo(b.s('startTime'));
      });
      final by = {for (final s in slots) s.id: s};
      final lost = held.where((id) => !by.containsKey(id)).toList();
      TextItem count(String key, String label, int least) => TextItem(
        key,
        label,
        initial: '${school.n(key) ?? 1}',
        kind: TextInputType.number,
        check: (text) {
          final value = int.tryParse(text.trim());
          return value != null && value >= least && value <= 0xffffffff
              ? null
              : t(
                  'Enter a whole number, $least or more.',
                  'Saisissez un nombre entier, $least ou plus.',
                );
        },
      );
      return FormPanel.on(
        bench,
        title: t('Timetable rules', 'Règles d’emploi du temps'),
        submit: t('Save', 'Enregistrer'),
        done: t('Rules saved.', 'Règles enregistrées.'),
        allowUnchanged: false,
        items: [
          ChoiceItem(
            'mode',
            t('Automatic timetables', 'Emplois du temps automatiques'),
            initial: school.opt('timetableGenerationMode') ?? 'weekly',
            options: {
              'weekly': t('The same every week', 'Identiques chaque semaine'),
              'free': t('Free to change week by week', 'Libres d’une semaine à l’autre'),
            },
          ),
          for (final rule in ScheduleRule.values)
            ToggleItem(rule.key, t(rule.label.$1, rule.label.$2), initial: rule.of(school)),
          HeadItem(t('Lessons of one subject', 'Cours d’une même matière')),
          PairItem(
            count('timetableMinPeriodSpan', t('Fewest in a row', 'Minimum consécutif'), 1),
            count('timetableMaxPeriodSpan', t('Most in a row', 'Maximum consécutif'), 1),
          ),
          count(
            'timetableMinDayGapSameSubject',
            t('Days between two of them', 'Jours entre deux séances'),
            0,
          ),
          CustomItem(
            _periods,
            t('Times to fill first', 'Créneaux à remplir en premier'),
            initial: held,
            help: lost.isEmpty
                ? null
                : t(
                    '${lost.length} chosen times no longer exist. They are kept until you clear them.',
                    '${lost.length} créneaux choisis n’existent plus. Ils sont conservés tant que vous ne les effacez pas.',
                  ),
            builder: (context, value, onChanged, _) {
              final now = (value! as List).cast<String>();
              if (slots.isEmpty) {
                return Text(
                  t('The weekly grid is empty.', 'La grille horaire est vide.'),
                  style: context.type.bodySmall,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (now.isNotEmpty)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => onChanged(<String>[]),
                        child: Text(t('Clear all', 'Tout effacer')),
                      ),
                    ),
                  Checklist(
                    options: {
                      for (final s in slots)
                        s.id: '${s.s('startTime')} – ${s.s('endTime')} · ${s.s('name')}',
                    },
                    value: now.toSet(),
                    groupOf: (id) {
                      final slot = by[id]!;
                      final day = weekdayName(slot.s('dayOfWeek'), t);
                      return years.length > 1 ? '$day · ${years[slot['academicYearId']]}' : day;
                    },
                    onChanged: (next) => onChanged([
                      ...now.where(next.contains),
                      ...next.where((id) => !now.contains(id)),
                      for (final id in lost)
                        if (now.contains(id) && !next.contains(id)) id,
                    ]),
                  ),
                ],
              );
            },
          ),
        ],
        onSubmit: (values) async {
          final least = values.i('timetableMinPeriodSpan'),
              most = values.i('timetableMaxPeriodSpan');
          if (least > most) {
            throw Refusal(
              t(
                'The most in a row cannot be below the fewest.',
                'Le maximum consécutif ne peut pas être inférieur au minimum.',
              ),
            );
          }
          await session.run('update-school-configuration', {
            'schoolId': work.schoolId,
            'timetableGenerationMode': values['mode'],
            for (final rule in ScheduleRule.values) rule.key: values[rule.key],
            'timetableMinPeriodSpan': least,
            'timetableMaxPeriodSpan': most,
            'timetableMinDayGapSameSubject': values.i('timetableMinDayGapSameSubject'),
            _periods: values[_periods],
          }, touches: _touches);
          await session.refreshSchool();
        },
      );
    },
  );
}
