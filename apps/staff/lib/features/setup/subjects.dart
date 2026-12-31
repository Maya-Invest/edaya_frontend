import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/book.dart' show natural;
import '../../core/class_context.dart' show catalogLabel;
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'grade_scale.dart' show score, scoreText;
import 'levels.dart';
import 'reference_lists.dart';

const _touches = ['subjects', 'teaching', 'report-setup'];
const _path = '/configuration/structure/subjects';

/// Categories some imported catalogues name by a short code.
String? _imported(String id) => switch (id.split(':subject-category:').last.toLowerCase()) {
  'scientific' || 'scientifique' => 'Scientifique',
  'literary' || 'litteraire' => 'Littéraire',
  'languages' || 'langues' => 'Langues',
  'humanities' || 'sciences-humaines' => 'Sciences humaines',
  'sport' => 'Sport',
  'arts' => 'Arts',
  _ => null,
};

/// The subjects of one level: how they count, how they are taught, and where
/// they stand on the report card.
class SubjectsPage extends StatelessWidget {
  const SubjectsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return Reads<(List<Json>, String?)>(
      topics: const ['levels', 'grading'],
      load: () async {
        final at = context.nav.location;
        final id = at.path.startsWith('$_path/') ? at.pathSegments.elementAtOrNull(3) : null;
        final named = at.queryParameters['level'];
        final levels = await context.book.levels();
        levels.sort((a, b) {
          final order = a.i('order').compareTo(b.i('order'));
          return order != 0 ? order : natural(a.s('name'), b.s('name'));
        });
        // A link to a subject may not say which level it belongs to.
        final own = id == null || named != null
            ? null
            : (await work.client.subjects.get(id)).opt('gradeLevelId');
        return (levels, own ?? levels.firstOrNull?.id);
      },
      waiting: Workbench(
        title: t('Subjects and report cards', 'Matières et bulletins'),
        body: const LoadingState(),
      ),
      builder: (context, data) {
        final (levels, first) = data;
        return levels.isEmpty || work.yearId == null
            ? Workbench(
                title: t('Subjects and report cards', 'Matières et bulletins'),
                body: EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: work.yearId == null
                      ? t('Prepare a school year first', 'Préparez d’abord une année scolaire')
                      : t('Add a grade level first', 'Ajoutez d’abord un niveau'),
                ),
              )
            // The list reads one level, so another level is another list.
            : _Subjects(levels, first!, key: ValueKey(first));
      },
    );
  }
}

class _Subjects extends StatelessWidget {
  const _Subjects(this.levels, this.first, {super.key});
  final List<Json> levels;
  final String first;

  Json _level(String? id) => levels.where((l) => l.id == id).firstOrNull ?? levels.first;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    String category(Json row) =>
        catalogLabel(row.opt('categoryName') ?? _imported(row.s('categoryId')) ?? '', lang.code);
    return ListBench(
      base: _path,
      byPath: true,
      title: t('Subjects and report cards', 'Matières et bulletins'),
      panelWidth: 540,
      defaults: {'level': first},
      topics: _touches,
      search: t('Subject, category or chapter', 'Matière, catégorie ou chapitre'),
      load: (query) async {
        final level = _level(query['level']).id;
        final config = await work.client.getReportConfiguration({
          'gradeLevelId': level,
          'academicYearId': work.yearId,
        });
        final subjects = config.list('subjects');
        final chapters = <String, List<Json>>{};
        if (reachesLevel(work, 'ACADEMIC_PROGRAM_READ', level) ||
            reachesLevel(work, 'ACADEMIC_PROGRAM_MANAGE', level)) {
          for (var i = 0; i < subjects.length; i += 50) {
            final matters = await work.client.subjectMatters.listAll({
              'subjectId': {
                r'$in': [for (final s in subjects.skip(i).take(50)) s.id],
              },
            });
            for (final matter in matters) {
              (chapters[matter.s('subjectId')] ??= []).add(matter);
            }
          }
        }
        final sections = config.list('modules')
          ..sort((a, b) => a.i('order').compareTo(b.i('order')));
        final places = {for (final (i, s) in sections.indexed) s.id: i};
        int place(Json s) => places[s['reportModuleId']] ?? sections.length;
        final rows = [
          for (final s in subjects)
            {
              ...s,
              'label': catalogLabel(s.s('name'), lang.code),
              'category': category(s),
              'section': place(s) < sections.length
                  ? sections[place(s)].s('name')
                  : lang.t('Not in a report section', 'Hors rubrique du bulletin'),
              'chapters': (chapters[s.id] ?? [])
                ..sort((a, b) => (a.n('sequenceOrder') ?? 0).compareTo(b.n('sequenceOrder') ?? 0)),
            },
        ];
        rows.sort((a, b) {
          final by = place(a).compareTo(place(b));
          if (by != 0) return by;
          final order = a.i('reportOrder').compareTo(b.i('reportOrder'));
          return order != 0 ? order : natural(a.s('label'), b.s('label'));
        });
        return ListPage.all(
          rows,
          query,
          search: (row) => [
            row['name'],
            row['label'],
            row['shortName'],
            row['category'],
            for (final c in row.list('chapters')) c['name'],
          ],
          where: (row) => query['category'] == null || row['categoryId'] == query['category'],
          extra: {...config, 'modules': sections, 'all': rows},
        );
      },
      labelOf: (row) => row.s('label'),
      emptyTitle: t('No subject here yet', 'Aucune matière pour le moment'),
      emptyIcon: Icons.menu_book_outlined,
      emptyDetail: t(
        'Each level has its own subjects, coefficients and chapters.',
        'Chaque niveau a ses matières, ses coefficients et ses chapitres.',
      ),
      actions: (context, bench, page) {
        final level = _level(bench.filter('level')).id;
        return [
          if (gradesLevel(work, level) && (page?.items.length ?? 0) > 1)
            OutlinedButton(
              onPressed: () => bench.act('arrange'),
              child: Text(t('Arrange the report card', 'Organiser le bulletin')),
            ),
          if (reachesLevel(work, 'ACADEMIC_PROGRAM_MANAGE', level))
            FilledButton.icon(
              onPressed: bench.create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(t('New subject', 'Nouvelle matière')),
            ),
        ];
      },
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Level', 'Niveau'),
          value: _level(bench.filter('level')).id,
          options: {for (final level in levels) level.id: level.s('name')},
          onChanged: (value) {
            bench.close();
            bench.setFilter({'level': value ?? first, 'category': null});
          },
        ),
        ChoiceFilter<String>(
          label: t('Category', 'Catégorie'),
          value: bench.filterOrNull('category'),
          options: {
            for (final row in (_config(bench)?.list('all') ?? const <Json>[]))
              if (row.s('category').isNotEmpty) row.s('categoryId'): row.s('category'),
          },
          onChanged: (value) => bench.setFilter({'category': value}),
        ),
      ],
      intro: (context, bench, page) => page?.extra == null
          ? null
          : _ReportCard(bench, page!.extra! as Json, _level(bench.filter('level'))),
      groupOf: (row) => row.s('section'),
      columns: [
        Col(
          label: t('Subject', 'Matière'),
          flex: 4,
          cell: (_, row) => TwoLine(
            row.s('label'),
            [
              if (row.s('category').isNotEmpty) row.s('category'),
              if (row.on('isOptional')) t('optional', 'facultative'),
            ].join(' · '),
          ),
        ),
        Col(
          label: t('Coefficient', 'Coefficient'),
          width: 100,
          end: true,
          cell: (_, row) =>
              Cell(row.n('coefficient') == null ? '—' : lang.number(row.n('coefficient')!)),
        ),
        Col(
          label: t('Lessons a week', 'Cours par semaine'),
          width: 140,
          end: true,
          from: 560,
          cell: (_, row) => Cell(row.opt('periodsPerWeek') ?? '—'),
        ),
        Col(
          label: t('Chapters', 'Chapitres'),
          width: 90,
          end: true,
          from: 660,
          cell: (_, row) => Cell('${row.list('chapters').length}'),
        ),
      ],
      csvName: 'subjects',
      csv: [
        (t('Subject', 'Matière'), (r) => r['label']),
        (t('Category', 'Catégorie'), (r) => r['category']),
        (t('Coefficient', 'Coefficient'), (r) => r['coefficient']),
        (t('Optional', 'Facultative'), (r) => r.on('isOptional')),
        (t('Lessons a week', 'Cours par semaine'), (r) => r['periodsPerWeek']),
        (t('Chapters', 'Chapitres'), (r) => r.list('chapters').length),
      ],
      panel: (context, bench, id, row) {
        final config = _config(bench);
        final level = _level(bench.filter('level'));
        final manages = reachesLevel(work, 'ACADEMIC_PROGRAM_MANAGE', level.id);
        final arranges = gradesLevel(work, level.id);
        if (config == null) return null;
        if (id == null) {
          return switch (bench.action) {
            'new' when manages => SubjectForm(bench, level, config, null),
            'section' when arranges => _SectionForm(bench, level, config),
            'arrange' when arranges => _ArrangeForm(bench, level, config),
            'pass' when arranges => _PassForm(bench, level, config),
            _ => null,
          };
        }
        if (row == null) return MissingRecord(bench);
        final chapters = holds(work, 'ACADEMIC_PROGRAM_MANAGE');
        return switch (bench.action) {
              'edit' when manages => SubjectForm(bench, level, config, row),
              'add-chapter' || 'edit-chapter' when chapters => _ChapterForm(bench, row),
              _ => null,
            } ??
            _Subject(bench, row, config, manages: manages, chapters: chapters);
      },
    );
  }

  static Json? _config(Bench bench) => bench.page().lastValue?.extra as Json?;
}

/// Ends a form, going back to the class page that asked for it if any.
void _finish(BuildContext context, Bench bench) {
  final back = context.nav.location.queryParameters['back'];
  if (back != null && back.startsWith('/classes/')) return context.nav.go(back);
  bench.endAction();
}

Json _where(Workspace work, Json level) => {
  'gradeLevelId': level.id,
  'academicYearId': work.yearId,
};

class _ReportCard extends StatelessWidget {
  const _ReportCard(this.bench, this.config, this.level);
  final Bench bench;
  final Json config, level;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final edits = gradesLevel(context.work, level.id);
    final pass = config.obj('settings').n('passThreshold');
    final sections = config.list('modules');
    final all = config.list('all');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Wrap(
        spacing: Gap.sm,
        runSpacing: Gap.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(t('Report sections', 'Rubriques du bulletin'), style: context.type.labelLarge),
          for (final section in sections)
            ActionChip(
              label: Text(
                '${section.s('name')} · ${all.where((s) => s['reportModuleId'] == section.id).length}'
                '${section['weightingMode'] == 'explicit' ? ' · ${t('weight', 'poids')} ${lang.number(section.n('explicitWeight') ?? 0)}' : ''}',
              ),
              tooltip: edits ? t('Edit this section', 'Modifier cette rubrique') : null,
              onPressed: edits ? () => bench.act('section', on: section.id) : null,
            ),
          if (sections.isEmpty)
            Text(t('none yet', 'aucune pour le moment'), style: context.type.bodySmall),
          if (edits)
            TextButton.icon(
              onPressed: () => bench.act('section'),
              icon: const Icon(Icons.add, size: 17),
              label: Text(t('Section', 'Rubrique')),
            ),
          const SizedBox(width: Gap.md),
          // The mark and its button move to the next line together.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  pass == null
                      ? t('No pass mark', 'Pas de seuil de réussite')
                      : t(
                          'Pass mark: ${lang.number(pass)}',
                          'Seuil de réussite : ${lang.number(pass)}',
                        ),
                  style: context.type.labelLarge,
                ),
              ),
              if (edits)
                TextButton(
                  onPressed: () => bench.act('pass'),
                  child: Text(pass == null ? t('Set one', 'Le définir') : t('Change', 'Changer')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Subject extends StatelessWidget {
  const _Subject(
    this.bench,
    this.row,
    this.config, {
    required this.manages,
    required this.chapters,
  });
  final Bench bench;
  final Json row, config;
  final bool manages, chapters;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final session = context.session;
    final section = config.list('modules').where((m) => m.id == row['reportModuleId']).firstOrNull;
    final entries = row.list('chapters');
    final low = row.n('minPeriodSpan'), high = row.n('maxPeriodSpan');
    return Inspector(
      cards: true,
      title: row.s('label'),
      subtitle: Text(row.s('category')),
      status: [if (row.on('isOptional')) StatusPill(t('Optional', 'Facultative'), tone: Tone.info)],
      onClose: bench.close,
      actions: [
        if (manages)
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),

        if (manages)
          TextButton(
            onPressed: () async {
              final sure = await confirm(
                context,
                title: t('Delete ${row.s('label')}?', 'Supprimer ${row.s('label')} ?'),
                detail: t(
                  'It disappears from every class of this level. A subject already taught or graded is kept.',
                  'Elle disparaît de toutes les classes du niveau. Une matière déjà enseignée ou notée est conservée.',
                ),
                action: t('Delete', 'Supprimer'),
                danger: true,
              );
              if (!sure || !context.mounted) return;
              final gone = await runNow(
                context,
                () => session.run('remove-subject', {'subjectId': row.id}, touches: _touches),
                done: t('Subject deleted.', 'Matière supprimée.'),
              );
              if (gone) bench.close();
            },
            child: Text(t('Delete', 'Supprimer')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('Details', 'Détails'),
            children: [
              Facts([
                (
                  t('Coefficient', 'Coefficient'),
                  row.n('coefficient') == null
                      ? t('Not set', 'Non défini')
                      : lang.number(row.n('coefficient')!),
                ),
                (
                  t('Report section', 'Rubrique du bulletin'),
                  section?.s('name') ?? t('None', 'Aucune'),
                ),
                (
                  t('Lessons a week', 'Cours par semaine'),
                  row.opt('periodsPerWeek') ?? t('Not set', 'Non défini'),
                ),
                if (low != null || high != null)
                  (
                    t('Periods in a row', 'Créneaux consécutifs'),
                    switch ((low, high)) {
                      (final a?, final b?) => t('$a to $b', '$a à $b'),
                      (final a?, _) => t('at least $a', 'au moins $a'),
                      (_, final b) => t('at most $b', 'au plus $b'),
                    },
                  ),
              ]),
            ],
          ),
          SectionCard(
            '${t('Chapters', 'Chapitres')} (${entries.length})',
            trailing: !chapters
                ? null
                : TextButton.icon(
                    onPressed: () => bench.act('add-chapter'),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(t('Add a chapter', 'Ajouter un chapitre')),
                  ),
            children: [
              if (entries.isEmpty)
                Text(
                  t(
                    'No chapter yet. Teachers follow their progress chapter by chapter.',
                    'Aucun chapitre. Les enseignants suivent leur progression chapitre par chapitre.',
                  ),
                  style: context.type.bodySmall,
                ),
              Ruled(gap: 2, [
                for (final entry in entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 30,
                          child: Text(
                            lang.number(entry.n('sequenceOrder') ?? 0),
                            style: context.type.titleSmall!.copyWith(color: context.ed.muted),
                          ),
                        ),
                        Expanded(
                          child: TwoLine(
                            entry.s('name'),
                            [
                              if (entry.n('estimatedHours') case final hours?)
                                '${lang.number(hours)} h',
                              if ((entry.n('progressWeight') ?? 1) != 1)
                                t(
                                  'weight ${lang.number(entry.n('progressWeight')!)}',
                                  'poids ${lang.number(entry.n('progressWeight')!)}',
                                ),
                              ?entry.opt('description'),
                            ].join(' · '),
                          ),
                        ),
                        if (chapters)
                          IconButton(
                            tooltip: t('Edit ${entry.s('name')}', 'Modifier ${entry.s('name')}'),
                            iconSize: 18,
                            onPressed: () => bench.act('edit-chapter', on: entry.id),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                      ],
                    ),
                  ),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// Adds or changes a subject. A new one is offered to every class of the level.
class SubjectForm extends StatelessWidget {
  const SubjectForm(this.bench, this.level, this.config, this.row, {super.key});
  final Bench bench;
  final Json level, config;
  final Json? row;

  @override
  Widget build(BuildContext context) =>
      FormRead<(List<Json>, List<Json>, Map<String, int>, List<Json>)>(
        bench,
        load: () async {
          final work = context.work;
          final book = context.book;
          Future<List<Json>> refs(Reference kind) async =>
              holds(work, 'ACADEMIC_CATALOG_READ') || holds(work, 'ACADEMIC_CATALOG_MANAGE')
              ? kind.resource(work).listAll({'schoolId': work.schoolId})
              : const [];
          final (categories, disciplines, offers, classes) = await (
            refs(Reference.categories),
            refs(Reference.disciplines),
            row == null
                ? Future.value(const <Json>[])
                : work.client.classSubjects.listAll({'subjectId': row!.id}),
            book.classes(),
          ).wait;
          return (
            categories,
            [
              for (final d in disciplines)
                if (d['isActive'] != false || d.id == row?['disciplineId']) d,
            ],
            {for (final offer in offers) offer.id: offer.i('participationRevision')},
            [
              for (final c in classes)
                if (c['gradeLevelId'] == level.id) c,
            ],
          );
        },
        builder: (context, data) {
          final t = context.t;
          final lang = context.lang;
          final work = context.work;
          final session = context.session;
          final (categories, disciplines, revisions, classes) = data;
          final arranges = gradesLevel(work, level.id);
          String? above(String text) => text.trim().isEmpty || (score(text) ?? 0) > 0
              ? null
              : t('Enter a number above zero.', 'Saisissez un nombre supérieur à zéro.');
          String? whole(String text) => text.trim().isEmpty || (int.tryParse(text.trim()) ?? 0) > 0
              ? null
              : t(
                  'Enter a whole number above zero.',
                  'Saisissez un nombre entier supérieur à zéro.',
                );
          final kept = row?.s('categoryId') ?? '';
          return FormPanel.on(
            bench,
            title: row?.s('label') ?? t('New subject', 'Nouvelle matière'),
            subtitle: Text(level.s('name')),
            submit: row == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
            done: t('Subject saved.', 'Matière enregistrée.'),
            allowUnchanged: row == null,
            onDone: () => _finish(context, bench),
            items: [
              TextItem('name', t('Name', 'Nom'), initial: row?.s('label') ?? '', max: 100),
              TextItem(
                'shortName',
                t('Short name', 'Nom court'),
                initial: row?.s('shortName') ?? '',
                required: false,
                max: 32,
              ),
              PickItem.of(
                'category',
                t('Category', 'Catégorie'),
                initial: kept,
                options: [
                  if (kept.isNotEmpty && !categories.any((c) => c.id == kept))
                    Pick(kept, row!.s('category')),
                  for (final c in categories) Pick(c.id, catalogLabel(c.s('name'), lang.code)),
                ],
              ),
              if (disciplines.isNotEmpty)
                PickItem.of(
                  'discipline',
                  t('Discipline', 'Discipline'),
                  initial: row?.s('disciplineId') ?? '',
                  required: false,
                  options: [for (final d in disciplines) Pick(d.id, d.s('name'))],
                ),
              HeadItem(t('On the report card', 'Sur le bulletin')),
              TextItem(
                'coefficient',
                t('Coefficient', 'Coefficient'),
                initial: row?.n('coefficient') == null ? '' : scoreText(row!.n('coefficient')!),
                required: false,
                kind: const TextInputType.numberWithOptions(decimal: true),
                check: above,
              ),
              if (arranges && config.list('modules').isNotEmpty)
                PickItem.of(
                  'section',
                  t('Section', 'Rubrique'),
                  initial: row?.s('reportModuleId') ?? '',
                  required: false,
                  options: [for (final m in config.list('modules')) Pick(m.id, m.s('name'))],
                ),
              ToggleItem(
                'isOptional',
                t(
                  'Optional: only chosen students take it',
                  'Facultative : seuls les élèves choisis la suivent',
                ),
                initial: row?.on('isOptional') ?? false,
              ),
              if (row != null) ...[
                HeadItem(t('In the timetable', 'Dans l’emploi du temps')),
                TextItem(
                  'weekly',
                  t('Lessons a week', 'Cours par semaine'),
                  initial: row!.s('periodsPerWeek'),
                  required: false,
                  kind: TextInputType.number,
                  check: whole,
                ),
                PairItem(
                  TextItem(
                    'least',
                    t('Fewest in a row', 'Minimum consécutif'),
                    initial: row!.s('minPeriodSpan'),
                    required: false,
                    kind: TextInputType.number,
                    check: whole,
                  ),
                  TextItem(
                    'most',
                    t('Most in a row', 'Maximum consécutif'),
                    initial: row!.s('maxPeriodSpan'),
                    required: false,
                    kind: TextInputType.number,
                    check: whole,
                  ),
                ),
              ],
              ChoiceItem(
                'color',
                t('Colour in the timetable', 'Couleur dans l’emploi du temps'),
                initial: row?.opt('color') ?? 'mint',
                options: {
                  'mint': t('Green', 'Vert'),
                  'sky': t('Blue', 'Bleu'),
                  'warm': t('Orange', 'Orange'),
                },
              ),
              if (row == null)
                NoteItem(
                  classes.isEmpty
                      ? t(
                          'No class in this level yet: the subject waits for the first one.',
                          'Aucune classe dans ce niveau : la matière attendra la première.',
                        )
                      : t(
                          'It will be offered in: ${classes.map((c) => c['name']).join(', ')}.',
                          'Elle sera proposée en : ${classes.map((c) => c['name']).join(', ')}.',
                        ),
                ),
            ],
            onSubmit: (values) async {
              final least = values.n('least'), most = values.n('most');
              if (least != null && most != null && least > most) {
                throw Refusal(
                  t(
                    'The most in a row cannot be below the fewest.',
                    'Le maximum consécutif ne peut pas être inférieur au minimum.',
                  ),
                );
              }
              final form = values.s(PanelForm.identity);
              final name = values.s('name');
              final details = {
                'name': name == row?.s('label') ? row!.s('name') : catalogLabel(name, 'fr'),
                'shortName': values.opt('shortName') ?? shorten(name),
                'color': values['color'],
                'isOptional': values['isOptional'],
                'categoryId': values.s('category'),
                if (disciplines.isNotEmpty) 'disciplineId': values.opt('discipline'),
                'coefficient': score(values.s('coefficient')),
                if (arranges) ...{
                  'reportModuleId': config.list('modules').isEmpty
                      ? row?.opt('reportModuleId')
                      : values.opt('section'),
                  'expectedReportConfigurationRevision': config.obj('settings').i('revision'),
                },
              };
              await (row == null
                  ? session.run('configure-subject', {
                      'id': form,
                      ..._where(work, level),
                      ...details,
                      'classSubjectIdsByClassGroupId': {
                        for (final c in classes) c.id: session.idFor('subject-$form-${c.id}'),
                      },
                    }, touches: _touches)
                  : session.run('update-subject', {
                      'subjectId': row!.id,
                      ...details,
                      'periodsPerWeek': values.n('weekly'),
                      'minPeriodSpan': least,
                      'maxPeriodSpan': most,
                      'expectedParticipationRevisions': revisions,
                    }, touches: _touches));
            },
          );
        },
      );
}

class _ChapterForm extends StatelessWidget {
  const _ChapterForm(this.bench, this.subject);
  final Bench bench;
  final Json subject;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    final entries = subject.list('chapters');
    final chapter = bench.action == 'add-chapter'
        ? null
        : entries.where((c) => c.id == bench.subject).firstOrNull;
    if (chapter == null && bench.action != 'add-chapter') return MissingRecord(bench);
    String? above(String text) => text.trim().isEmpty || (score(text) ?? 0) > 0
        ? null
        : t('Enter a number above zero.', 'Saisissez un nombre supérieur à zéro.');
    String text(String key, num? fallback) {
      final value = chapter == null ? fallback : chapter.n(key);
      return value == null ? '' : scoreText(value);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FormPanel.on(
            bench,
            key: ValueKey(chapter?.id),
            title: chapter?.s('name') ?? t('New chapter', 'Nouveau chapitre'),
            subtitle: Text(subject.s('label')),
            submit: chapter == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
            done: t('Chapter saved.', 'Chapitre enregistré.'),
            allowUnchanged: chapter == null,
            onDone: () => _finish(context, bench),
            items: [
              TextItem('name', t('Title', 'Titre'), initial: chapter?.s('name') ?? '', max: 200),
              TextItem(
                'shortName',
                t('Short title', 'Titre court'),
                initial: chapter?.s('shortName') ?? '',
                required: false,
                max: 32,
              ),
              PairItem(
                TextItem(
                  'order',
                  t('Position', 'Position'),
                  initial: text('sequenceOrder', entries.length + 1),
                  check: above,
                ),
                TextItem(
                  'hours',
                  t('Expected hours', 'Heures prévues'),
                  initial: text('estimatedHours', null),
                  required: false,
                  check: above,
                ),
              ),
              TextItem(
                'weight',
                t('Weight in the progress', 'Poids dans la progression'),
                initial: text('progressWeight', 1),
                check: above,
                help: t(
                  'A chapter of weight 2 counts twice as much as one of weight 1.',
                  'Un chapitre de poids 2 compte deux fois plus qu’un chapitre de poids 1.',
                ),
              ),
              TextItem(
                'description',
                t('Description', 'Description'),
                initial: chapter?.s('description') ?? '',
                required: false,
                lines: 4,
              ),
            ],
            onSubmit: (values) => session.run('configure-subject-matter', {
              'id': chapter?.id ?? values.s(PanelForm.identity),
              'subjectId': subject.id,
              'name': values.s('name'),
              'shortName': values.opt('shortName') ?? shorten(values.s('name')),
              'description': values.opt('description'),
              'sequenceOrder': score(values.s('order')),
              'progressWeight': score(values.s('weight')),
              'estimatedHours': score(values.s('hours')),
            }, touches: _touches),
          ),
        ),
        if (chapter != null)
          DeleteBar(
            name: chapter.s('name'),
            detail: t(
              'A chapter classes already worked on is kept.',
              'Un chapitre déjà travaillé en classe est conservé.',
            ),
            onDelete: () => session.run('remove-subject-matter', {
              'subjectMatterId': chapter.id,
            }, touches: _touches),
            onGone: () => _finish(context, bench),
          ),
      ],
    );
  }
}

class _SectionForm extends StatelessWidget {
  const _SectionForm(this.bench, this.level, this.config);
  final Bench bench;
  final Json level, config;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final sections = config.list('modules');
    final section = sections.where((m) => m.id == bench.subject).firstOrNull;
    if (section == null && bench.subject != null) return MissingRecord(bench);
    final base = {..._where(work, level), 'expectedRevision': config.obj('settings').i('revision')};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FormPanel.on(
            bench,
            key: ValueKey(section?.id),
            title: section?.s('name') ?? t('New report section', 'Nouvelle rubrique'),
            subtitle: Text(level.s('name')),
            submit: section == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
            done: t('Section saved.', 'Rubrique enregistrée.'),
            allowUnchanged: section == null,
            items: [
              TextItem(
                'name',
                t('Name', 'Nom'),
                initial: section?.s('name') ?? '',
                max: 100,
                hint: t('Sciences', 'Matières scientifiques'),
              ),
              TextItem(
                'shortName',
                t('Short name', 'Nom court'),
                initial: section?.s('shortName') ?? '',
                required: false,
                max: 32,
              ),
              ChoiceItem(
                'mode',
                t('How it counts in the average', 'Comment elle compte dans la moyenne'),
                initial: section?.opt('weightingMode') ?? 'subject_coefficients',
                options: {
                  'subject_coefficients': t('Sum of its coefficients', 'Somme de ses coefficients'),
                  'explicit': t('A weight of its own', 'Un poids propre'),
                },
              ),
              TextItem(
                'weight',
                t('Weight', 'Poids'),
                initial: section?.n('explicitWeight') == null
                    ? ''
                    : scoreText(section!.n('explicitWeight')!),
                when: (v) => v['mode'] == 'explicit',
                check: (text) => (score(text) ?? 0) > 0
                    ? null
                    : t('Enter a number above zero.', 'Saisissez un nombre supérieur à zéro.'),
              ),
            ],
            onSubmit: (values) => session.run('configure-report-modules', {
              ...base,
              'action': 'save',
              'module': {
                'id': section?.id ?? values.s(PanelForm.identity),
                'name': values.s('name'),
                'shortName': values.opt('shortName') ?? shorten(values.s('name')),
                'order':
                    section?.i('order') ??
                    sections.fold(0, (last, m) => m.i('order') > last ? m.i('order') : last) + 1,
                'weightingMode': values['mode'],
                'explicitWeight': values['mode'] == 'explicit' ? score(values.s('weight')) : null,
              },
            }, touches: _touches),
          ),
        ),
        if (section != null)
          DeleteBar(
            name: section.s('name'),
            detail: t(
              'Its subjects are kept, outside any section.',
              'Ses matières sont conservées, hors rubrique.',
            ),
            onDelete: () => session.run('configure-report-modules', {
              ...base,
              'action': 'delete',
              'moduleId': section.id,
            }, touches: _touches),
            onGone: bench.endAction,
          ),
      ],
    );
  }
}

class _PassForm extends StatelessWidget {
  const _PassForm(this.bench, this.level, this.config);
  final Bench bench;
  final Json level, config;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final session = context.session;
    final pass = config.obj('settings').n('passThreshold');
    final scale = policyOf(level, work.yearId)?.obj('scale');
    if (scale == null) {
      return Inspector(
        title: t('Pass mark', 'Seuil de réussite'),
        onClose: bench.endAction,
        child: Notice(
          t(
            'Choose the grading scale of this level first.',
            'Choisissez d’abord le barème de ce niveau.',
          ),
          tone: Tone.warn,
          action: TextButton(
            onPressed: () => context.nav.open('/configuration/structure/details', {'id': level.id}),
            child: Text(t('Open the level', 'Ouvrir le niveau')),
          ),
        ),
      );
    }
    final low = scale.n('minScore')!, high = scale.n('maxScore')!;
    final digits = scale.i('decimalPlaces');
    return FormPanel.on(
      bench,
      title: t('Pass mark', 'Seuil de réussite'),
      subtitle: Text(level.s('name')),
      submit: t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: false,
      items: [
        TextItem(
          'pass',
          t('Average needed to pass', 'Moyenne nécessaire pour réussir'),
          initial: pass == null ? '' : scoreText(pass),
          required: false,
          kind: const TextInputType.numberWithOptions(decimal: true),
          help: t('Leave empty for none.', 'Laissez vide pour ne pas en fixer.'),
          check: (text) {
            if (text.trim().isEmpty) return null;
            final value = score(text);
            return value != null &&
                    value >= low &&
                    value <= high &&
                    double.parse(value.toStringAsFixed(digits)) == value
                ? null
                : t(
                    'Enter a mark between ${lang.number(low)} and ${lang.number(high)}, with at most $digits decimals.',
                    'Saisissez une note entre ${lang.number(low)} et ${lang.number(high)}, avec $digits décimales au plus.',
                  );
          },
        ),
      ],
      onSubmit: (values) => session.run('configure-report-settings', {
        ..._where(work, level),
        'expectedRevision': config.obj('settings').i('revision'),
        'passThreshold': score(values.s('pass')),
      }, touches: _touches),
    );
  }
}

/// The report card as one list: sections with their subjects below, each
/// moved by dragging or with the arrows.
class _ArrangeForm extends StatelessWidget {
  const _ArrangeForm(this.bench, this.level, this.config);
  final Bench bench;
  final Json level, config;

  static const _none = '-';

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final sections = config.list('modules');
    final all = config.list('all');
    final names = {
      for (final m in sections) 'm:${m.id}': m.s('name'),
      'm:$_none': t('Not in a section', 'Hors rubrique'),
      for (final s in all) 's:${s.id}': s.s('label'),
    };
    final initial = [
      for (final m in sections) ...[
        'm:${m.id}',
        for (final s in all)
          if (s['reportModuleId'] == m.id) 's:${s.id}',
      ],
      'm:$_none',
      for (final s in all)
        if (!sections.any((m) => m.id == s['reportModuleId'])) 's:${s.id}',
    ];
    return FormPanel.on(
      bench,
      title: t('Arrange the report card', 'Organiser le bulletin'),
      subtitle: Text(level.s('name')),
      submit: t('Save this order', 'Enregistrer cet ordre'),
      done: t('Report card arranged.', 'Bulletin organisé.'),
      allowUnchanged: false,
      items: [
        CustomItem(
          'order',
          t('Sections and subjects', 'Rubriques et matières'),
          initial: initial,
          builder: (context, value, onChanged, _) =>
              _Arranger((value! as List).cast<String>(), names, onChanged),
        ),
      ],
      onSubmit: (values) async {
        final form = values.s(PanelForm.identity);
        final order = (values['order'] as List).cast<String>();
        final modules = [
          for (final key in order)
            if (key.startsWith('m:') && key != 'm:$_none') key.substring(2),
        ];
        var revision = config.obj('settings').i('revision');
        if (modules.join() != sections.map((m) => m.id).join()) {
          await session.once(
            'sections-$form-${modules.join()}',
            () => session.run('configure-report-modules', {
              ..._where(work, level),
              'expectedRevision': revision,
              'action': 'reorder',
              'moduleOrders': [
                for (final (i, id) in modules.indexed) {'moduleId': id, 'order': i + 1},
              ],
            }),
          );
          final now = await work.client.getReportConfiguration(_where(work, level));
          revision = now.obj('settings').i('revision');
        }
        final assignments = <Json>[];
        String? section;
        var place = 0;
        for (final key in order) {
          if (key.startsWith('m:')) {
            section = key == 'm:$_none' ? null : key.substring(2);
            place = 0;
          } else {
            assignments.add({'subjectId': key.substring(2), 'moduleId': section, 'order': ++place});
          }
        }
        await session.run('configure-report-modules', {
          ..._where(work, level),
          'expectedRevision': revision,
          'action': 'assign',
          'assignments': assignments,
        }, touches: _touches);
      },
    );
  }
}

class _Arranger extends StatelessWidget {
  const _Arranger(this.order, this.names, this.onChanged);
  final List<String> order;
  final Map<String, String> names;
  final ValueChanged<Object?> onChanged;

  /// A section moves with its subjects.
  int _span(int i) {
    if (!order[i].startsWith('m:')) return 1;
    final next = order.indexWhere((k) => k.startsWith('m:'), i + 1);
    return (next < 0 ? order.length : next) - i;
  }

  void _move(int from, int to) {
    final span = _span(from);
    if (to > from && to < from + span) return;
    final next = [...order];
    final block = next.sublist(from, from + span);
    next.removeRange(from, from + span);
    var at = to > from ? to - span : to;
    // A section lands between sections, never inside another one.
    if (block.first.startsWith('m:')) {
      while (at < next.length && !next[at].startsWith('m:')) {
        at++;
      }
    } else if (at < 1) {
      at = 1;
    }
    onChanged([...next.take(at), ...block, ...next.skip(at)]);
  }

  void _step(int i, int by) {
    if (!order[i].startsWith('m:')) return _move(i, by < 0 ? i - 1 : i + 2);
    if (by > 0) {
      final next = i + _span(i);
      if (next < order.length) _move(i, next + _span(next));
    } else {
      final before = order.lastIndexWhere((k) => k.startsWith('m:'), i - 1);
      if (before >= 0) _move(i, before);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final last = order.lastIndexWhere((k) => k.startsWith('m:'));
    return ReorderableListView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: order.length,
      onReorderItem: (from, to) => _move(from, to > from ? to + 1 : to),
      itemBuilder: (context, i) {
        final key = order[i];
        final section = key.startsWith('m:');
        final name = names[key] ?? key;
        final up = section ? i > 0 : i > 1;
        final down = section ? i < last : i < order.length - 1;
        return Padding(
          key: ValueKey(key),
          padding: EdgeInsetsDirectional.only(start: section ? 0 : Gap.lg, top: section ? 10 : 0),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: i,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Icon(Icons.drag_indicator, size: 18, color: context.ed.muted),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Text(
                  name,
                  style: section ? context.type.titleSmall : context.type.bodyMedium,
                ),
              ),
              IconButton(
                tooltip: t('Move $name up', 'Monter $name'),
                iconSize: 18,
                onPressed: up ? () => _step(i, -1) : null,
                icon: const Icon(Icons.keyboard_arrow_up),
              ),
              IconButton(
                tooltip: t('Move $name down', 'Descendre $name'),
                iconSize: 18,
                onPressed: down ? () => _step(i, 1) : null,
                icon: const Icon(Icons.keyboard_arrow_down),
              ),
            ],
          ),
        );
      },
    );
  }
}
