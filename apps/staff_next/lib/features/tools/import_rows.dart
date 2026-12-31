import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/import_problems.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'import_desk.dart';
import 'import_kind.dart';
import 'import_text.dart';

/// Every row of an import: what it changes, or what keeps it out.
class ImportRows extends StatelessWidget {
  const ImportRows(this.desk, {super.key});
  final ImportDesk desk;

  static const _size = 50;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final detail = desk.detail!;
    final rows = desk.matched();
    final from = desk.page * _size;
    final shown = rows.skip(from).take(_size).toList();
    final outcomes = desk.outcomes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SearchField(
              value: desk.text,
              onChanged: (text) => desk.look(text: text),
              hint: t('Any value of a row', 'Une valeur de la ligne'),
              width: 240,
            ),
            if (detail.files.length > 1)
              ChoiceFilter<String>(
                label: t('File', 'Fichier'),
                value: desk.file.isEmpty ? null : desk.file,
                options: {
                  for (final file in detail.files.values) file.s('fileId'): file.s('fileName'),
                },
                onChanged: (value) => desk.look(file: value ?? ''),
              ),
            for (final key in {...outcomes.keys, if (desk.outcome.isNotEmpty) desk.outcome})
              FilterChip(
                label: Text('${outcomeName(key, t)} · ${lang.number(outcomes[key] ?? 0)}'),
                selected: desk.outcome == key,
                onSelected: (on) => desk.look(outcome: on ? key : ''),
              ),
          ],
        ),
        const SizedBox(height: Gap.md),
        if (detail.running)
          Notice(
            t(
              'The rows below are updated once the import is finished.',
              'Les lignes ci-dessous sont actualisées à la fin de l’import.',
            ),
          ),
        if (rows.isEmpty)
          EmptyState(title: t('No row matches', 'Aucune ligne ne correspond'))
        else
          for (final row in shown) _Row(desk, row, key: ValueKey(row.id)),
        if (rows.length > _size)
          Pager(
            offset: from,
            count: shown.length,
            total: rows.length,
            onPrevious: from == 0 ? null : () => desk.turn(-1),
            onNext: from + _size >= rows.length ? null : () => desk.turn(1),
          ),
      ],
    );
  });
}

class _Row extends StatelessWidget {
  const _Row(this.desk, this.row, {super.key});
  final ImportDesk desk;
  final Json row;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final detail = desk.detail!;
    final open = desk.opened == row.id;
    final source = row.obj('source');
    final file = detail.files[source['fileId']]!;
    final title = ImportDesk.title(row);
    final place = t('row ${source['row']}', 'ligne ${source['row']}');
    final outcome = row.s('outcome');
    // Before a check nothing is known about the rows yet.
    final known = detail.state != 'draft';
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.ed.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: () => desk.open(row.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm, horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TwoLine(
                        title.isEmpty ? kindName(ImportKind.parse(row['type'])!, t) : title,
                        '${file.s('fileName')} · $place',
                      ),
                    ),
                    if (known && ImportDesk.warns(row) && outcome == 'pending') ...[
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: context.ed.warn,
                        semanticLabel: outcomeName('warnings', t),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (known) StatusPill(_one(outcome, t), tone: outcomeTone(outcome)),
                    const SizedBox(width: 6),
                    Icon(open ? Icons.expand_less : Icons.expand_more, color: context.ed.muted),
                  ],
                ),
              ),
            ),
          ),
          if (known)
            for (final issue in row.list('issues')) _Issue(desk, row, issue, open: open),
          if (open) _Values(row, known: known),
        ],
      ),
    );
  });

  static String _one(String outcome, Translate t) => switch (outcome) {
    'pending' => t('Ready', 'Prête'),
    'created' => t('Created', 'Créée'),
    'updated' => t('Changed', 'Modifiée'),
    'unchanged' => t('Already the same', 'Déjà identique'),
    'skipped' => t('Left as it was', 'Laissée telle quelle'),
    'cancelled' => t('Stopped', 'Arrêtée'),
    _ => outcomeName(outcome, t),
  };
}

class _Issue extends StatelessWidget {
  const _Issue(this.desk, this.row, this.issue, {required this.open});
  final ImportDesk desk;
  final Json row, issue;
  final bool open;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final warning = issue['severity'] == 'warning';
    final column = ImportDesk.column(issue);
    final instead = issue.strings('replacementColumns');
    final settles = desk.settles(issue);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                if (column != null)
                  TextSpan(
                    text: '${fieldName(column, t)} : ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                TextSpan(
                  text:
                      importProblem(issue.s('code'), t) ??
                      t(
                        'Check this value (${issue.s('code')}).',
                        'Vérifiez cette valeur (${issue.s('code')}).',
                      ),
                ),
                if (instead.isNotEmpty)
                  TextSpan(
                    text: t(
                      ' Use ${instead.join(' or ')} instead.',
                      ' Utilisez plutôt ${instead.join(' ou ')}.',
                    ),
                  ),
              ],
            ),
            style: context.type.bodySmall!.copyWith(
              color: warning ? context.ed.warn : context.ed.danger,
            ),
          ),
          if (settles)
            open
                ? _Decide(desk, row.id, issue.s('column'))
                : Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => desk.open(row.id),
                      child: Text(t('Choose the right one', 'Choisir la bonne fiche')),
                    ),
                  ),
        ],
      ),
    );
  });
}

/// The records a row may be about, to settle it without a new file.
class _Decide extends StatelessWidget {
  const _Decide(this.desk, this.row, this.field);
  final ImportDesk desk;
  final String row, field;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final target = field == 'target';
    final idle = desk.busy == null && desk.sending == null;
    Future<void> settle(String? id) => runNow(
      context,
      () => desk.resolve(row, field, target: id),
      done: t('Choice saved', 'Choix enregistré'),
    );
    return Reads<List<Json>>(
      key: ValueKey((row, field, desk.detail!.revision)),
      load: () => desk.service.candidates(desk.detail!, row, field),
      builder: (context, options) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (options.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                t('No matching record was found.', 'Aucune fiche correspondante.'),
                style: context.type.bodySmall,
              ),
            ),
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: TwoLine(
                      option.opt('name') ?? option.opt('shortName') ?? option.id,
                      [
                        if (option.opt('name') != null) ?option.opt('shortName'),
                        option.opt('identifier') ?? option.id,
                      ].join(' · '),
                    ),
                  ),
                  AsyncButton(
                    label: target
                        ? t('Update this one', 'Modifier celle-ci')
                        : t('Use this one', 'Utiliser celle-ci'),
                    onPressed: idle ? () => settle(option.id) : null,
                  ),
                ],
              ),
            ),
          if (target)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AsyncButton(
                  label: t(
                    'None of these: create a new record',
                    'Aucune : créer une nouvelle fiche',
                  ),
                  onPressed: idle ? () => settle(null) : null,
                ),
              ),
            ),
        ],
      ),
    );
  });
}

class _Values extends StatelessWidget {
  const _Values(this.row, {required this.known});
  final Json row;
  final bool known;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final changes = known ? ImportDesk.changes(row) : const <FieldChange>[];
    final both = row['current'] != null && row['proposed'] != null;
    String text(String? value) => value == null
        ? t('not given', 'non fourni')
        : value.isEmpty
        ? t('empty', 'vide')
        : value;
    final moved = both ? changes.where((x) => x.old != x.next).toList() : changes;
    final raw = row.obj('raw');
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (changes.isNotEmpty) ...[
            Text(
              !both
                  ? t('New record', 'Nouvelle fiche')
                  : moved.isEmpty
                  ? t('Nothing changes', 'Rien ne change')
                  : t('What changes', 'Ce qui change'),
              style: context.type.titleSmall,
            ),
            const SizedBox(height: 6),
            Facts([
              for (final x in moved)
                (
                  fieldName(x.field, t),
                  both ? '${text(x.old)} → ${text(x.next)}' : text(x.next ?? x.old),
                ),
            ]),
            const SizedBox(height: Gap.md),
          ],
          Text(t('In the file', 'Dans le fichier'), style: context.type.titleSmall),
          const SizedBox(height: 6),
          Facts([
            for (final MapEntry(:key, :value) in raw.entries)
              (key, text(value == null ? '' : '$value')),
          ]),
        ],
      ),
    );
  }
}
