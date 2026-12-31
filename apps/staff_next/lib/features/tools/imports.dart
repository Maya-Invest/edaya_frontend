import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/school_today.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/steps.dart';
import 'import_kind.dart';
import 'import_pages.dart';
import 'import_service.dart';
import 'import_start.dart';
import 'import_text.dart';

const importsPath = '/configuration/tools/imports';

/// Brings spreadsheets into the school: what, the files, a check of every
/// row, the import, its result. The address says where the work stands:
/// nothing chosen, `?kind=`, then the import's own id.
class ImportsPage extends StatelessWidget {
  const ImportsPage({super.key});

  @override
  Widget build(BuildContext context) => BenchScope(
    base: importsPath,
    builder: (context, bench) {
      final kind = ImportKind.parse(bench.query['kind']);
      final allowed = kind != null && kind.allowed(context.work);
      if (bench.selectedId case final id?) {
        return ImportPage(id, kind: allowed ? kind : null, step: bench.query['step']);
      }
      if (bench.query['view'] == 'history') return const _History();
      return LScopedView<ImportStart>.put(
        () => ImportStart(context.session),
        builder: (context, start) => allowed ? StartFiles(start, kind) : const _What(),
      );
    },
  );
}

/// The first question: what the file is about.
class _What extends StatelessWidget {
  const _What();

  static const _groups = [
    (
      ('People', 'Personnes'),
      [
        ImportKind.students,
        ImportKind.guardians,
        ImportKind.links,
        ImportKind.teachers,
        ImportKind.staff,
      ],
    ),
    (
      ('Classes and teaching', 'Classes et enseignement'),
      [
        ImportKind.classes,
        ImportKind.subjects,
        ImportKind.offerings,
        ImportKind.assignments,
        ImportKind.chapters,
      ],
    ),
    (('Money', 'Finances'), [ImportKind.billing, ImportKind.payments]),
    (('Reference lists', 'Listes de référence'), [ImportKind.disciplines, ImportKind.placements]),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return StepPage(
      title: t('Import', 'Importer'),
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.nav.open(importsPath, {'view': 'history'}),
          icon: const Icon(Icons.history, size: 18),
          label: Text(t('Past imports', 'Imports passés')),
        ),
      ],
      steps: importSteps(t),
      at: 0,
      question: t('What do you want to import?', 'Que voulez-vous importer ?'),
      help: t(
        'Setting up a new school? Start with classes, then subjects, students and their guardians: each file builds on the one before.',
        'Vous démarrez une école ? Commencez par les classes, puis les matières, les élèves et leurs responsables : chaque fichier s’appuie sur le précédent.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (work.yearId == null)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.lg),
              child: Notice(
                t(
                  'Create a school year before importing.',
                  'Créez une année scolaire avant d’importer.',
                ),
                tone: Tone.warn,
              ),
            ),
          const _Unfinished(),
          for (final (label, kinds) in _groups)
            if ([
                  for (final kind in kinds)
                    if (kind.allowed(work)) kind,
                ]
                case final open when open.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: Text(t(label.$1, label.$2), style: context.type.titleSmall),
              ),
              _Kinds(open),
              const SizedBox(height: Gap.lg),
            ],
        ],
      ),
    );
  }
}

class _Kinds extends StatelessWidget {
  const _Kinds(this.kinds);
  final List<ImportKind> kinds;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final t = context.t;
      final open = context.work.yearId != null;
      final columns = (box.maxWidth / 290).floor().clamp(1, 3);
      final width = (box.maxWidth - Gap.md * (columns - 1)) / columns;
      Widget card(ImportKind kind) => Semantics(
        button: true,
        child: Material(
          color: context.ed.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: context.ed.line),
            borderRadius: BorderRadius.circular(Corner.surface),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: open ? () => context.nav.set({'kind': kind.key}) : null,
            child: Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(kindIcon(kind), size: 22, color: context.ed.primary),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kindName(kind, t), style: context.type.titleSmall),
                        const SizedBox(height: 2),
                        Text(kindHint(kind, t), style: context.type.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return Column(
        spacing: Gap.md,
        children: [
          for (var i = 0; i < kinds.length; i += columns)
            // Cards side by side end at the same height.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Gap.md,
                children: [
                  for (final kind in kinds.skip(i).take(columns))
                    SizedBox(width: width, child: card(kind)),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// This person's imports that were started and never carried out.
class _Unfinished extends StatelessWidget {
  const _Unfinished();

  @override
  Widget build(BuildContext context) {
    final service = ImportService(context.work);
    return Reads<List<Json>>(
      topics: const ['imports'],
      load: service.history,
      waiting: const SizedBox.shrink(),
      failed: (_, _, _) => const SizedBox.shrink(),
      builder: (context, rows) {
        final t = context.t;
        final open = [
          for (final row in rows)
            if (service.owns(row) &&
                row['academicYearId'] == context.work.yearId &&
                const {'draft', 'validated', 'running'}.contains(row['state']))
              row,
        ];
        if (open.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: Gap.lg),
          child: TitledCard(
            title: t('To finish', 'À terminer'),
            rows: true,
            action: open.length > 3 ? t('See all', 'Tout voir') : null,
            onAction: open.length > 3
                ? () => context.nav.open(importsPath, {'view': 'history'})
                : null,
            child: Column(
              children: [
                for (final row in open.take(3))
                  Semantics(
                    link: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Corner.control),
                      onTap: () => context.nav.open('$importsPath/${row.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: TitledCard.inset,
                          vertical: Gap.sm,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.lang.dateTime(
                                  schoolTime(context.work, row.opt('createdAt')),
                                ),
                                style: context.type.titleSmall,
                              ),
                            ),
                            StatusPill(
                              importState(row.s('state'), t),
                              tone: importTone(row.s('state')),
                            ),
                            const SizedBox(width: Gap.sm),
                            Icon(Icons.chevron_right, size: 20, color: context.ed.muted),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Every import of the school, the latest first.
class _History extends StatelessWidget {
  const _History();

  static Future<List<Json>> _all(ImportService service) async {
    final found = <String, Json>{};
    String? before;
    // Read back to the first import, a hundred at a time.
    while (found.length < 2000) {
      final page = await service.history(before: before);
      final fresh = page.where((row) => !found.containsKey(row.id)).toList();
      found.addAll({for (final row in fresh) row.id: row});
      if (fresh.isEmpty || page.length < 100) break;
      before = page.last.id;
    }
    return [...found.values];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final service = ImportService(work);
    return ListBench(
      base: importsPath,
      title: t('Past imports', 'Imports passés'),
      byPath: true,
      above: BackLink(t('Import', 'Importer'), onTap: () => context.nav.open(importsPath)),
      topics: const ['imports'],
      load: (query) async => ListPage.all(
        await _all(service),
        query,
        where: (row) =>
            (query['state'] ?? row['state']) == row['state'] &&
            (query['by'] == null || service.owns(row)),
      ),
      labelOf: (row) => t(
        'Import of ${lang.dateTime(schoolTime(work, row.opt('createdAt')))}',
        'Import du ${lang.dateTime(schoolTime(work, row.opt('createdAt')))}',
      ),
      emptyIcon: Icons.upload_file_outlined,
      emptyTitle: t('No import yet', 'Aucun import pour le moment'),
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('state'),
          options: {for (final key in importStates) key: importState(key, t)},
          onChanged: (value) => bench.setFilter({'state': value}),
        ),
        FilterChip(
          label: Text(t('Only mine', 'Les miens')),
          selected: bench.filter('by') == 'me',
          onSelected: (on) => bench.setFilter({'by': on ? 'me' : null}),
        ),
      ],
      columns: [
        Col(
          label: t('Started', 'Commencé'),
          flex: 3,
          cell: (_, row) => TwoLine(
            lang.dateTime(schoolTime(work, row.opt('createdAt'))),
            service.owns(row) ? t('By you', 'Par vous') : t('By a colleague', 'Par un collègue'),
          ),
        ),
        Col(
          label: t('School year', 'Année scolaire'),
          width: 150,
          from: 620,
          cell: (_, row) => Cell(service.years[row['academicYearId']] ?? '—'),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 140,
          cell: (_, row) =>
              StatusPill(importState(row.s('state'), t), tone: importTone(row.s('state'))),
        ),
      ],
      panel: (_, _, _, _) => null,
    );
  }
}
