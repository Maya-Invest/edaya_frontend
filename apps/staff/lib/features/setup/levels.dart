import 'dart:async';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'grade_scale.dart';
import 'reference_lists.dart';
import 'scales.dart' show scaleSpan;

const _touches = ['levels', 'classes', 'grading'];

bool gradesLevel(Workspace work, String? level) =>
    reachesLevel(work, 'REPORT_CARD_CONFIGURE', level);

/// Whether a right covers one grade level.
bool reachesLevel(Workspace work, String permission, String? level) => work
    .scopes(permission)
    .any(
      (scope) => switch (scope) {
        SchoolGrantScope() => true,
        AllGrantScope(:final grain) => grain == GrantGrain.gradeLevel,
        GradeLevelGrantScope(:final gradeLevelId) => gradeLevelId == level,
        _ => false,
      },
    );

Json? policyOf(Json level, String? year) =>
    (level.list('gradingPolicies')..sort((a, b) => b.i('revision').compareTo(a.i('revision'))))
        .where((p) => p['academicYearId'] == year)
        .firstOrNull;

/// A scale is best chosen before the first mark, so before the year starts.
bool _open(Workspace work) {
  final year = work.year;
  return year != null &&
      year['status'] == 'published' &&
      schoolToday(work).compareTo(year.day('endDate')) <= 0;
}

class LevelsPage extends StatelessWidget {
  const LevelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final configures = holds(work, 'SCHOOL_CONFIGURE');
    return ListBench(
      base: '/configuration/structure/details',
      title: t('Grade levels', 'Niveaux'),
      topics: const ['levels', 'classes', 'grading'],
      search: t('Level or cycle', 'Niveau ou cycle'),
      load: (query) async {
        final book = context.book;
        final (levels, classes) = await (
          work.client.gradeLevels.listAll({'schoolId': work.schoolId}),
          book.classes(),
        ).wait;
        levels.sort((a, b) {
          final order = a.i('order').compareTo(b.i('order'));
          return order != 0 ? order : plain(a.s('name')).compareTo(plain(b.s('name')));
        });
        return ListPage.all(
          [
            for (final level in levels)
              {...level, 'classes': classes.where((c) => c['gradeLevelId'] == level.id).length},
          ],
          query,
          search: (row) => [row['name'], row['shortName'], row['cycle']],
        );
      },
      labelOf: (row) => row.s('name'),
      emptyTitle: t('No grade level yet', 'Aucun niveau pour le moment'),
      emptyIcon: Icons.stairs_outlined,
      actions: (context, bench, _) => [
        if (configures)
          OutlinedButton(
            onPressed: () => bench.create(on: 'several'),
            child: Text(t('Several levels', 'Plusieurs niveaux')),
          ),
        if (configures)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New level', 'Nouveau niveau')),
          ),
      ],
      columns: [
        Col(
          label: t('Level', 'Niveau'),
          flex: 3,
          cell: (_, row) => TwoLine(row.s('name'), row.opt('cycle')),
        ),
        Col(
          label: t('Classes', 'Classes'),
          width: 90,
          end: true,
          cell: (_, row) => Cell('${row['classes']}'),
        ),
        Col(
          label: t('Graded with', 'Noté avec'),
          flex: 2,
          from: 520,
          cell: (context, row) {
            final policy = policyOf(row, work.yearId);
            return policy == null
                ? StatusPill(t('No scale', 'Sans barème'), tone: Tone.warn)
                : TwoLine(
                    policy.obj('scale').s('name'),
                    scaleSpan(policy.obj('scale'), lang, lang.t),
                  );
          },
        ),
      ],
      csvName: 'grade-levels',
      csv: [
        (t('Level', 'Niveau'), (r) => r['name']),
        (t('Short name', 'Nom court'), (r) => r['shortName']),
        (t('Cycle', 'Cycle'), (r) => r['cycle']),
        (t('Order', 'Ordre'), (r) => r['order']),
        (t('Classes', 'Classes'), (r) => r['classes']),
      ],
      panel: (context, bench, id, row) {
        final all = bench.page().lastValue?.items ?? const <Json>[];
        if (id == null) {
          if (bench.action != 'new' || !configures) return null;
          return bench.subject == 'several'
              ? _SeveralForm(bench, all)
              : _form(context, bench, null, all);
        }
        if (row == null) return MissingRecord(bench);
        return switch (bench.action) {
              'edit' when configures => _form(context, bench, row, all),
              'grading' when gradesLevel(work, id) && _open(work) => _ScaleForm(bench, row),
              _ => null,
            } ??
            _Level(bench, row, configures);
      },
    );
  }

  Widget _form(BuildContext context, Bench bench, Json? row, List<Json> all) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final cycles = {for (final level in all) ?level.opt('cycle')};
    final next = all.fold(0, (last, l) => l.i('order') > last ? l.i('order') : last) + 1;
    return FormPanel.on(
      bench,
      title: row?.s('name') ?? t('New grade level', 'Nouveau niveau'),
      submit: row == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: row == null,
      items: [
        TextItem(
          'name',
          t('Name', 'Nom'),
          initial: row?.s('name') ?? '',
          max: 100,
          hint: t('6th grade', 'Sixième'),
        ),
        TextItem(
          'shortName',
          t('Short name', 'Nom court'),
          initial: row?.s('shortName') ?? '',
          required: false,
          max: 32,
          hint: '6ème',
        ),
        TextItem(
          'cycle',
          t('Cycle', 'Cycle'),
          initial: row?.s('cycle') ?? '',
          required: false,
          help: cycles.isEmpty
              ? null
              : t('Used so far: ${cycles.join(', ')}', 'Déjà utilisés : ${cycles.join(', ')}'),
        ),
        TextItem(
          'order',
          t('Position in lists', 'Position dans les listes'),
          initial: '${row?.i('order') ?? next}',
          kind: TextInputType.number,
          check: (text) => (int.tryParse(text.trim()) ?? 0) > 0
              ? null
              : t(
                  'Enter a whole number above zero.',
                  'Saisissez un nombre entier supérieur à zéro.',
                ),
        ),
      ],
      onSubmit: (values) async {
        final id = row?.id ?? 'gl-${values[PanelForm.identity]}';
        await session.run('configure-grade-level', {
          'id': id,
          'schoolId': work.schoolId,
          'name': values.s('name'),
          'shortName': values.opt('shortName') ?? shorten(values.s('name')),
          'cycle': values.opt('cycle'),
          'order': values.i('order'),
        }, touches: _touches);
        if (row == null) bench.opensNext(id);
      },
    );
  }
}

class _Level extends StatefulWidget {
  const _Level(this.bench, this.row, this.configures);
  final Bench bench;
  final Json row;
  final bool configures;

  @override
  State<_Level> createState() => _LevelState();
}

class _LevelState extends State<_Level> {
  Timer? _poll;

  /// Marks are worked out again in the background after a scale change.
  void _follow(Json? policy) {
    _poll?.cancel();
    if (policy?['status'] != 'updating') return;
    final session = context.session;
    _poll = Timer(const Duration(seconds: 5), () => session.touch(const ['grading']));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final session = context.session;
    final bench = widget.bench;
    final row = widget.row;
    final policy = policyOf(row, work.yearId);
    final grades = gradesLevel(work, row.id);
    final classes = row.i('classes');
    _follow(classes > 0 ? policy : null);
    final at = {'level': row.id};
    return Inspector(
      cards: true,
      title: row.s('name'),
      subtitle: row.opt('cycle') == null ? null : Text(row.s('cycle')),
      onClose: bench.close,
      actions: [
        if (widget.configures) ...[
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),
          if (classes == 0)
            TextButton(
              onPressed: () async {
                final sure = await confirm(
                  context,
                  title: t('Delete “${row.s('name')}”?', 'Supprimer « ${row.s('name')} » ?'),
                  detail: t(
                    'It has no class this year. Levels with subjects or earlier classes are kept.',
                    'Ce niveau n’a pas de classe cette année. S’il a des matières ou d’anciennes classes, il est conservé.',
                  ),
                  action: t('Delete', 'Supprimer'),
                  danger: true,
                );
                if (!sure || !context.mounted) return;
                final gone = await runNow(context, () async {
                  await work.client.gradeLevels.delete(id: row.id);
                  session.touch(_touches);
                }, done: t('Level deleted.', 'Niveau supprimé.'));
                if (gone) bench.close();
              },
              child: Text(t('Delete', 'Supprimer')),
            ),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('Details', 'Détails'),
            children: [
              Facts([
                (t('Short name', 'Nom court'), row.opt('shortName') ?? '—'),
                (t('Position in lists', 'Position dans les listes'), '${row.i('order')}'),
              ]),
            ],
          ),
          SectionCard(
            t('How this level is graded', 'Comment ce niveau est noté'),
            trailing: grades && _open(work)
                ? TextButton(
                    onPressed: () => bench.act('grading'),
                    child: Text(
                      policy == null
                          ? t('Choose a scale', 'Choisir un barème')
                          : t('Change', 'Changer'),
                    ),
                  )
                : null,
            children: [
              if (policy == null)
                Text(
                  t('No grading scale for this year.', 'Aucun barème pour cette année.'),
                  style: context.type.bodySmall,
                )
              else ...[
                TwoLine(
                  policy.obj('scale').s('name'),
                  scaleSpan(policy.obj('scale'), lang, lang.t),
                ),
                const SizedBox(height: Gap.sm),
                switch (policy['status']) {
                  // Without a class there is no average to work out.
                  'updating' when classes > 0 => Notice(
                    t(
                      'Averages are being worked out again with this scale.',
                      'Les moyennes sont en cours de recalcul avec ce barème.',
                    ),
                    tone: Tone.info,
                  ),
                  'failed' => Notice(
                    t(
                      'Averages could not be worked out again. Results still use the earlier scale.',
                      'Le recalcul des moyennes a échoué. Les résultats utilisent encore l’ancien barème.',
                    ),
                    tone: Tone.danger,
                    action: !grades
                        ? null
                        : TextButton(
                            onPressed: () => runNow(
                              context,
                              () => session.run(
                                'retry-grading',
                                {
                                  'gradeLevelId': row.id,
                                  'academicYearId': work.yearId,
                                  'expectedRevision': policy['revision'],
                                },
                                touches: const ['grading'],
                              ),
                              done: t('Started again.', 'Relancé.'),
                            ),
                            child: Text(t('Try again', 'Réessayer')),
                          ),
                  ),
                  _ => const SizedBox.shrink(),
                },
              ],
            ],
          ),
          SectionCard(
            t('Also for this level', 'Aussi pour ce niveau'),
            children: [
              Ruled(gap: 0, [
                PanelLink(
                  icon: Icons.meeting_room_outlined,
                  label: t('Classes', 'Classes'),
                  detail: classes == 0 ? t('None this year', 'Aucune cette année') : '$classes',
                  onTap: () => context.nav.open('/configuration/structure/classes', at),
                ),
                PanelLink(
                  icon: Icons.menu_book_outlined,
                  label: t('Subjects and report cards', 'Matières et bulletins'),
                  onTap: () => context.nav.open('/configuration/structure/subjects', at),
                ),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// The scales a level can be graded with.
List<Json> _usable(List<Json> scales) => [
  for (final raw in scales)
    if (GradeScale(raw) case final scale
        when scale.continuous &&
            scale.intervals.isNotEmpty &&
            scale.minimum == 0 &&
            scale.maximum > 0)
      raw,
];

/// The levels typed one per line, each with its short name after a comma.
List<({String name, String short})> levelLines(String text) => [
  for (final line in text.split('\n'))
    if (line.split(',') case [final name, ...final rest] when name.trim().isNotEmpty)
      (name: name.trim(), short: shorten(rest.join(',').trim().isEmpty ? name : rest.join(','))),
];

/// A new school has a dozen levels. They share their cycle and their scale, so
/// one form adds them all.
class _SeveralForm extends StatelessWidget {
  const _SeveralForm(this.bench, this.all);
  final Bench bench;
  final List<Json> all;

  @override
  Widget build(BuildContext context) => FormRead<List<Json>>(
    bench,
    load: () {
      final work = context.work;
      return gradesLevel(work, null) && _open(work)
          ? work.client.gradeScales.listAll({'schoolId': work.schoolId})
          : Future.value(const []);
    },
    builder: (context, scales) {
      final t = context.t;
      final lang = context.lang;
      final work = context.work;
      final session = context.session;
      final usable = _usable(scales);
      final next = all.fold(0, (last, l) => l.i('order') > last ? l.i('order') : last) + 1;
      return FormPanel.on(
        bench,
        title: t('Several levels', 'Plusieurs niveaux'),
        submit: t('Add these levels', 'Ajouter ces niveaux'),
        done: t('Levels added.', 'Niveaux ajoutés.'),
        allowUnchanged: false,
        items: [
          TextItem(
            'names',
            t('Levels', 'Niveaux'),
            lines: 10,
            help: t(
              'One per line, in teaching order. A short name can follow a comma.',
              'Un par ligne, dans l’ordre des études. Un nom court peut suivre une virgule.',
            ),
            hint: t('7th grade, G7\n8th grade, G8', 'Cinquième, 5ème\nQuatrième, 4ème'),
            check: (text) {
              final seen = {for (final level in all) plain(level.s('name'))};
              for (final line in levelLines(text)) {
                if (line.name.length > 100) {
                  return t('${line.name} is too long.', '${line.name} est trop long.');
                }
                if (!seen.add(plain(line.name))) {
                  return t('${line.name} is already there.', '${line.name} existe déjà.');
                }
              }
              return null;
            },
          ),
          TextItem('cycle', t('Cycle', 'Cycle'), required: false),
          if (usable.isNotEmpty)
            PickItem.of(
              'scale',
              t('Scale', 'Barème'),
              required: false,
              initial: usable.length == 1 ? usable.single.id : '',
              options: [
                for (final s in usable) Pick(s.id, s.s('name'), scaleSpan(s, lang, lang.t)),
              ],
            ),
        ],
        onSubmit: (values) async {
          final scale = usable.where((s) => s.id == values['scale']).firstOrNull;
          // Sending the form again after a failure finishes what is missing.
          final there = {
            for (final level in await work.client.gradeLevels.listAll({'schoolId': work.schoolId}))
              level.id: level,
          };
          for (final (i, line) in levelLines(values.s('names')).indexed) {
            final id = 'gl-${values[PanelForm.identity]}-$i';
            await session.run('configure-grade-level', {
              'id': id,
              'schoolId': work.schoolId,
              'name': line.name,
              'shortName': line.short,
              'cycle': values.opt('cycle'),
              'order': next + i,
            }, touches: _touches);
            final policy = there[id] == null ? null : policyOf(there[id]!, work.yearId);
            if (scale == null || policy != null) continue;
            await session.run('configure-grading', {
              'gradeLevelId': id,
              'academicYearId': work.yearId,
              'scaleId': scale.id,
              'expectedScaleRevision': scale.i('revision'),
              'expectedRevision': 0,
              'confirmed': true,
            }, touches: _touches);
          }
        },
      );
    },
  );
}

class _ScaleForm extends StatelessWidget {
  const _ScaleForm(this.bench, this.row);
  final Bench bench;
  final Json row;

  @override
  Widget build(BuildContext context) => FormRead<(Json, List<Json>)>(
    bench,
    load: () {
      final work = context.work;
      return (
        work.client.gradeLevels.get(row.id),
        work.client.gradeScales.listAll({'schoolId': work.schoolId}),
      ).wait;
    },
    builder: (context, data) {
      final t = context.t;
      final lang = context.lang;
      final work = context.work;
      final session = context.session;
      final (fresh, scales) = data;
      final policy = policyOf(fresh, work.yearId);
      final usable = _usable(scales);
      return FormPanel.on(
        bench,
        title: t('Grading scale', 'Barème de notation'),
        subtitle: Text('${row.s('name')} · ${work.year?.s('name')}'),
        submit: t('Use this scale', 'Utiliser ce barème'),
        done: t('Scale changed.', 'Barème modifié.'),
        allowUnchanged: false,
        items: [
          if (policy != null)
            NoteItem(
              t(
                'All results of this level for the year are worked out again with the new scale.',
                'Tous les résultats de ce niveau pour l’année seront recalculés avec le nouveau barème.',
              ),
              tone: Tone.warn,
            ),
          PickItem.of(
            'scale',
            t('Scale', 'Barème'),
            initial: usable.any((s) => s.id == policy?.obj('scale').id)
                ? policy!.obj('scale').id
                : '',
            options: [for (final s in usable) Pick(s.id, s.s('name'), scaleSpan(s, lang, lang.t))],
            help: t(
              'Scales that start at 0 and have at least one range.',
              'Barèmes commençant à 0 avec au moins un intervalle.',
            ),
          ),
        ],
        onSubmit: (values) {
          final scale = usable.firstWhere((s) => s.id == values['scale']);
          if (scale.id == policy?.obj('scale').id) throw const Stopped();
          return session.run('configure-grading', {
            'gradeLevelId': row.id,
            'academicYearId': work.yearId,
            'scaleId': scale.id,
            'expectedScaleRevision': scale.i('revision'),
            'expectedRevision': policy?.i('revision') ?? 0,
            'confirmed': true,
          }, touches: _touches);
        },
      );
    },
  );
}
