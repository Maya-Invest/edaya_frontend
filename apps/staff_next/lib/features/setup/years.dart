import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_dates.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'reference_lists.dart' show shorten;

StatusPill yearPill(String? status, Translate t) => switch (status) {
  'published' => StatusPill(t('Open', 'Ouverte'), tone: Tone.ok),
  'archived' => StatusPill(t('Archived', 'Archivée')),
  _ => StatusPill(t('Draft', 'Brouillon'), tone: Tone.warn),
};

String _span(Json row, Lang lang) =>
    '${lang.date(row.day('startDate'), utc: true)} – ${lang.date(row.day('endDate'), utc: true)}';

/// School years with their terms. A year is prepared as a draft, opened, then
/// archived.
class YearsPage extends StatelessWidget {
  const YearsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final configures = work.can('SCHOOL_CONFIGURE');
    return ListBench(
      base: '/configuration/academic',
      title: t('School years', 'Années scolaires'),
      panelWidth: 560,
      topics: const ['school'],
      search: t('Name or date', 'Nom ou date'),
      load: (query) async {
        final years = yearsFor(work.catalog, work.member);
        final terms = work.catalog.list('periods')
          ..sort((a, b) => a.s('startDate').compareTo(b.s('startDate')));
        return ListPage.all(
          [
            for (final year in years)
              {
                ...year,
                'terms': [
                  for (final p in terms)
                    if (p['academicYearId'] == year['id']) p,
                ],
              },
          ],
          query,
          search: (row) => [row['name'], row['shortName'], row['startDate'], row['endDate']],
          where: (row) => query['status'] == null || row['status'] == query['status'],
        );
      },
      labelOf: (row) => row.s('name'),
      emptyTitle: t('No school year yet', 'Aucune année scolaire pour le moment'),
      emptyIcon: Icons.date_range_outlined,
      actions: (context, bench, _) => [
        if (configures)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Prepare a year', 'Préparer une année')),
          ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('State', 'État'),
          value: bench.filterOrNull('status'),
          options: {
            'published': t('Open', 'Ouverte'),
            'draft': t('Draft', 'Brouillon'),
            'archived': t('Archived', 'Archivée'),
          },
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
      ],
      columns: [
        Col(
          label: t('School year', 'Année scolaire'),
          flex: 3,
          cell: (_, row) => TwoLine(row.s('name'), _span(row, lang)),
        ),
        Col(
          label: t('Terms', 'Périodes'),
          width: 90,
          end: true,
          from: 420,
          cell: (_, row) => Cell('${row.list('terms').length}'),
        ),
        Col(
          label: t('State', 'État'),
          width: 130,
          cell: (_, row) => yearPill(row.opt('status'), t),
        ),
      ],
      csvName: 'academic-years',
      csv: [
        (t('School year', 'Année scolaire'), (r) => r['name']),
        (t('Start', 'Début'), (r) => r.day('startDate')),
        (t('End', 'Fin'), (r) => r.day('endDate')),
        (t('State', 'État'), (r) => r['status']),
      ],
      panel: (context, bench, id, row) {
        final all = yearsFor(work.catalog, work.member);
        if (id == null) {
          return bench.action == 'new' && configures ? _new(context, bench, all) : null;
        }
        if (row == null) return MissingRecord(bench);
        final live = configures && row['status'] != 'archived';
        final term = row.list('terms').where((p) => p.id == bench.subject).firstOrNull;
        return switch (bench.action) {
              'edit' when live => _yearForm(context, bench, row),
              'term' when live => _termForm(context, bench, row, term),
              _ => null,
            } ??
            _Year(bench, row, all, live);
      },
    );
  }

  Widget _new(BuildContext context, Bench bench, List<Json> all) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    // The year after the last one, with the same shape.
    final last = all.firstOrNull;
    String later(String key, String fallback) {
      final day = SchoolDates.parse(last?.day(key) ?? '');
      return day == null
          ? fallback
          : SchoolDates.iso(DateTime.utc(day.year + 1, day.month, day.day));
    }

    final now = clock().year;
    final start = later('startDate', '$now-09-01'), end = later('endDate', '${now + 1}-07-02');
    final held = last == null
        ? 3
        : work.catalog.list('periods').where((p) => p['academicYearId'] == last.id).length;
    return FormPanel.on(
      bench,
      title: t('Prepare a school year', 'Préparer une année scolaire'),
      submit: t('Create as draft', 'Créer en brouillon'),
      done: t('School year created.', 'Année scolaire créée.'),
      items: [
        NoteItem(
          t(
            'A draft year is only seen here. Open it when classes and terms are ready.',
            'Une année en brouillon n’est visible qu’ici. Ouvrez-la quand les classes et les périodes sont prêtes.',
          ),
        ),
        PairItem(
          DateItem('start', t('First day', 'Premier jour'), initial: start, required: true),
          DateItem('end', t('Last day', 'Dernier jour'), initial: end, required: true),
        ),
        TextItem(
          'name',
          t('Name', 'Nom'),
          required: false,
          max: 32,
          help: t(
            'Leave empty to name it after its two years.',
            'Laissez vide pour reprendre ses deux années.',
          ),
        ),
        ChoiceItem(
          'terms',
          t('Terms', 'Périodes'),
          initial: held == 2 ? 'semester' : 'trimester',
          options: {
            'trimester': t('Three terms', 'Trois trimestres'),
            'semester': t('Two semesters', 'Deux semestres'),
            'none': t('Add them later', 'Les ajouter plus tard'),
          },
          help: t(
            'Their dates are proposed and can be changed afterwards.',
            'Leurs dates sont proposées et restent modifiables.',
          ),
        ),
      ],
      onSubmit: (values) async {
        final from = values.s('start'), to = values.s('end');
        if (from.compareTo(to) >= 0) {
          throw Refusal(
            t('The last day must come after the first.', 'Le dernier jour doit suivre le premier.'),
          );
        }
        final id = values.s(PanelForm.identity);
        final name = values.opt('name') ?? '${from.substring(0, 4)}-${to.substring(0, 4)}';
        await session.once(
          'year-$id',
          () => session.run('create-academic-year', {
            'id': id,
            'schoolId': work.schoolId,
            'name': name,
            'shortName': shorten(name),
            'startDate': from,
            'endDate': to,
          }),
        );
        if (values['terms'] != 'none') {
          final terms = SchoolDates.template(values.s('terms'), from, to);
          for (final (i, term) in terms.indexed) {
            if (term.start.isEmpty) continue;
            await session.once(
              'year-$id-$i',
              () => session.run('create-academic-period', {
                'id': session.idFor('year-$id-$i'),
                'schoolId': work.schoolId,
                'academicYearId': id,
                'name': term.label,
                'type': values['terms'],
                'isPublished': false,
                'startDate': term.start,
                'endDate': term.end,
              }),
            );
          }
        }
        await session.refreshSchool();
        bench.opensNext(id);
      },
    );
  }

  Widget _yearForm(BuildContext context, Bench bench, Json year) {
    final t = context.t;
    return FormPanel.on(
      bench,
      title: year.s('name'),
      submit: t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: false,
      items: _dated(context, year),
      onSubmit: (values) async {
        _ordered(values, t);
        if (year
            .list('terms')
            .any(
              (p) =>
                  p.day('startDate').compareTo(values.s('start')) < 0 ||
                  p.day('endDate').compareTo(values.s('end')) > 0,
            )) {
          throw Refusal(
            t(
              'Some terms fall outside these dates. Change them first.',
              'Des périodes dépassent ces dates. Modifiez-les d’abord.',
            ),
          );
        }
        await _save(context, year, values, term: false);
      },
    );
  }

  Widget _termForm(BuildContext context, Bench bench, Json year, Json? term) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final siblings = [
      for (final p in year.list('terms'))
        if (p.id != term?.id) p,
    ];
    final kinds = {for (final p in siblings) p.opt('type')};
    final after = siblings.lastOrNull?.day('endDate');
    final next = after == null
        ? year.day('startDate')
        : SchoolDates.iso(SchoolDates.civil(after)!.add(const Duration(days: 1)));
    final kind = term == null ? kinds.singleOrNull ?? 'trimester' : term.opt('type');
    return FormPanel.on(
      bench,
      title: term?.s('name') ?? t('New term', 'Nouvelle période'),
      subtitle: Text(year.s('name')),
      submit: term == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: term == null,
      items: [
        ..._dated(
          context,
          term ?? {'startDate': next, 'endDate': year.day('endDate')},
          first: year.day('startDate'),
          last: year.day('endDate'),
        ),
        ChoiceItem(
          'type',
          t('Kind', 'Type'),
          initial: kind,
          options: {
            'trimester': t('Term', 'Trimestre'),
            'semester': t('Semester', 'Semestre'),
            if (kind != 'trimester' && kind != 'semester')
              kind: kind ?? t('Not specified', 'Non précisé'),
          },
        ),
      ],
      onSubmit: (values) async {
        _ordered(values, t);
        final from = values.s('start'), to = values.s('end');
        if (from.compareTo(year.day('startDate')) < 0 || to.compareTo(year.day('endDate')) > 0) {
          throw Refusal(
            t(
              'The term must stay within the school year.',
              'La période doit rester dans l’année scolaire.',
            ),
          );
        }
        final moved = term == null || term.day('startDate') != from || term.day('endDate') != to;
        final other = !moved
            ? null
            : siblings
                  .where(
                    (p) =>
                        p.day('startDate').compareTo(to) <= 0 &&
                        p.day('endDate').compareTo(from) >= 0,
                  )
                  .firstOrNull;
        if (other != null) {
          throw Refusal(
            t(
              'These dates overlap ${other.s('name')}.',
              'Ces dates chevauchent ${other.s('name')}.',
            ),
          );
        }
        if (term != null) return _save(context, term, values, term: true);
        await session.run('create-academic-period', {
          'id': values.s(PanelForm.identity),
          'schoolId': work.schoolId,
          'academicYearId': year.id,
          'name': values.s('name'),
          'shortName': values.opt('shortName') ?? shorten(values.s('name')),
          'type': values['type'],
          'isPublished': false,
          'startDate': from,
          'endDate': to,
        });
        await session.refreshSchool();
      },
    );
  }

  List<FormItem> _dated(BuildContext context, Json row, {String? first, String? last}) {
    final t = context.t;
    return [
      TextItem('name', t('Name', 'Nom'), initial: row.s('name'), max: 100),
      TextItem(
        'shortName',
        t('Short name', 'Nom court'),
        initial: row.s('shortName'),
        required: false,
        max: 32,
      ),
      PairItem(
        DateItem(
          'start',
          t('First day', 'Premier jour'),
          initial: row.day('startDate'),
          first: first,
          last: last,
        ),
        DateItem(
          'end',
          t('Last day', 'Dernier jour'),
          initial: row.day('endDate'),
          first: first,
          last: last,
        ),
      ),
    ];
  }

  void _ordered(FormValues values, Translate t) {
    if (values.s('start').compareTo(values.s('end')) > 0) {
      throw Refusal(
        t('The last day must come after the first.', 'Le dernier jour doit suivre le premier.'),
      );
    }
  }

  /// Years and terms are saved whole, so the current record is read first and
  /// a change made elsewhere is never lost.
  Future<void> _save(
    BuildContext context,
    Json row,
    FormValues values, {
    required bool term,
  }) async {
    final t = context.lang.t;
    final session = context.session;
    final work = context.work;
    final resource = term ? work.client.academicPeriods : work.client.academicYears;
    final fresh = await resource.get(row.id);
    const read = ['name', 'shortName', 'startDate', 'endDate', 'status', 'type', 'isPublished'];
    if (read.any((key) => '${fresh[key]}' != '${row[key]}')) {
      await session.refreshSchool();
      throw Refusal(
        t(
          'Someone else changed these dates meanwhile. Close and reopen the form.',
          'Quelqu’un a modifié ces dates entre-temps. Fermez puis rouvrez le formulaire.',
        ),
      );
    }
    await resource.save({
      ...fresh,
      'name': values.s('name'),
      'shortName': values.opt('shortName') ?? shorten(values.s('name')),
      if (row.day('startDate') != values.s('start')) 'startDate': values.s('start'),
      if (row.day('endDate') != values.s('end')) 'endDate': values.s('end'),
      if (term) 'type': values['type'],
    });
    await session.refreshSchool();
  }
}

class _Year extends StatelessWidget {
  const _Year(this.bench, this.year, this.all, this.live);
  final Bench bench;
  final Json year;
  final List<Json> all;

  /// It can still be edited.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final runs = work.can('SCHOOL_LIFECYCLE_MANAGE');
    final status = year.opt('status');
    final open = all.where((y) => y['status'] == 'published').firstOrNull;
    final terms = year.list('terms');
    return Inspector(
      cards: true,
      title: year.s('name'),
      subtitle: Text(_span(year, lang)),
      status: [yearPill(status, t)],
      onClose: bench.close,
      actions: [
        if (runs && status == 'draft' && open == null)
          FilledButton(
            onPressed: () => _change(
              context,
              'publish-academic-year',
              {'academicYearId': year.id},
              title: t('Open ${year.s('name')}?', 'Ouvrir ${year.s('name')} ?'),
              detail: t(
                'It becomes the school’s current year for staff, teachers and families.',
                'Elle devient l’année en cours pour le personnel, les enseignants et les familles.',
              ),
              word: t('Open the year', 'Ouvrir l’année'),
            ),
            child: Text(t('Open the year', 'Ouvrir l’année')),
          ),
        if (live)
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),
        if (runs && status == 'published')
          TextButton(
            onPressed: () => _change(
              context,
              'archive-academic-year',
              {'academicYearId': year.id},
              title: t('Archive ${year.s('name')}?', 'Archiver ${year.s('name')} ?'),
              detail: t(
                'Everything in it becomes read-only for good, and the school has no open year until another is opened.',
                'Tout son contenu passe définitivement en lecture seule, et l’école n’a plus d’année ouverte jusqu’à l’ouverture d’une autre.',
              ),
              word: t('Archive', 'Archiver'),
              danger: true,
            ),
            child: Text(t('Archive', 'Archiver')),
          ),
        if (live && status == 'draft' && terms.isEmpty)
          TextButton(
            onPressed: () => _delete(context, year, term: false),
            child: Text(t('Delete', 'Supprimer')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status == 'draft' && open != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  '${open.s('name')} is open. Archive it before opening this one.',
                  '${open.s('name')} est ouverte. Archivez-la avant d’ouvrir celle-ci.',
                ),
              ),
            ),
          if (status == 'archived')
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(t('This year is read-only.', 'Cette année est en lecture seule.')),
            ),
          SectionCard(
            t('Terms', 'Périodes'),
            trailing: !live
                ? null
                : TextButton.icon(
                    onPressed: () => bench.act('term'),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(t('Add a term', 'Ajouter une période')),
                  ),
            children: [
              if (terms.isEmpty)
                Text(
                  t(
                    'No term yet. Marks and report cards need at least one.',
                    'Aucune période. Les notes et bulletins en demandent au moins une.',
                  ),
                  style: context.type.bodySmall,
                ),
              Ruled(gap: 2, [
                for (final term in terms)
                  Row(
                    children: [
                      Expanded(child: TwoLine(term.s('name'), _span(term, lang))),
                      yearPill(term.on('isPublished') ? 'published' : 'draft', t),
                      if (live && runs && !term.on('isPublished'))
                        TextButton(
                          onPressed: () => _change(
                            context,
                            'publish-academic-period',
                            {'academicPeriodId': term.id},
                            title: t('Open ${term.s('name')}?', 'Ouvrir ${term.s('name')} ?'),
                            detail: t(
                              'Teachers can then enter marks for it. An open term cannot go back to draft.',
                              'Les enseignants peuvent alors y saisir des notes. Une période ouverte ne redevient pas un brouillon.',
                            ),
                            word: t('Open the term', 'Ouvrir la période'),
                          ),
                          child: Text(t('Open', 'Ouvrir')),
                        ),
                      if (live) ...[
                        IconButton(
                          tooltip: t('Edit', 'Modifier'),
                          iconSize: 18,
                          onPressed: () => bench.act('term', on: term.id),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        if (!term.on('isPublished'))
                          IconButton(
                            tooltip: t('Delete', 'Supprimer'),
                            iconSize: 18,
                            onPressed: () => _delete(context, term, term: true),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ],
                  ),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _change(
    BuildContext context,
    String command,
    Json body, {
    required String title,
    required String detail,
    required String word,
    bool danger = false,
  }) async {
    final session = context.session;
    final t = context.t;
    if (!await confirm(context, title: title, detail: detail, action: word, danger: danger) ||
        !context.mounted) {
      return;
    }
    await runNow(context, () async {
      await session.run(command, body);
      await session.refreshSchool();
    }, done: t('Done.', 'C’est fait.'));
  }

  Future<void> _delete(BuildContext context, Json row, {required bool term}) async {
    final session = context.session;
    final work = context.work;
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Delete ${row.s('name')}?', 'Supprimer ${row.s('name')} ?'),
      detail: t('Only drafts can be deleted.', 'Seuls les brouillons peuvent être supprimés.'),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(context, () async {
      await (term ? work.client.academicPeriods : work.client.academicYears).delete(id: row.id);
      await session.refreshSchool();
    }, done: t('Deleted.', 'Supprimé.'));
    if (gone && !term) bench.close();
  }
}
