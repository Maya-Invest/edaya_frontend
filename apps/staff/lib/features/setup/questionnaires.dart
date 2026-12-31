import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/uuid.dart';
import '../shared/list_bench.dart';
import 'reference_lists.dart';

const _topics = ['feedback-templates'];
const _limit = 20;

/// Questions families answer, ready to be used by a campaign.
class QuestionnairesPage extends StatelessWidget {
  const QuestionnairesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = holds(work, 'FAMILY_FEEDBACK_CAMPAIGN_MANAGE');
    return ListBench(
      base: '/configuration/family-feedback-templates',
      title: t('Family questionnaires', 'Questionnaires des familles'),
      topics: _topics,
      panelWidth: 500,
      search: t('Title or description', 'Titre ou description'),
      load: (query) async {
        final found = await work.client.requestRoute<List<dynamic>>(
          'POST',
          '/core/queries/list-family-feedback-templates',
          body: {'includeArchived': query['show'] == 'all'},
        );
        return ListPage.all(
          [
            for (final row in found.cast<Json>())
              {
                ...row,
                'questions': row.list('questions')
                  ..sort((a, b) => a.i('order').compareTo(b.i('order'))),
              },
          ],
          query,
          search: (row) => [
            row['title'],
            row['description'],
            for (final q in row.list('questions')) q['label'],
          ],
        );
      },
      labelOf: (row) => row.s('title'),
      emptyTitle: t('No questionnaire yet', 'Aucun questionnaire pour le moment'),
      emptyDetail: t(
        'Write the questions once and reuse them in every campaign.',
        'Rédigez les questions une fois et réutilisez-les dans chaque campagne.',
      ),
      emptyIcon: Icons.quiz_outlined,
      actions: (context, bench, _) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New questionnaire', 'Nouveau questionnaire')),
          ),
      ],
      filters: (context, bench) => [
        FilterChip(
          label: Text(t('Show archived', 'Afficher les archivés')),
          selected: bench.filter('show') == 'all',
          onSelected: (on) => bench.setFilter({'show': on ? 'all' : null}),
        ),
      ],
      columns: [
        Col(
          label: t('Questionnaire', 'Questionnaire'),
          flex: 4,
          cell: (_, row) => TwoLine(row.s('title'), row.opt('description')),
        ),
        Col(
          label: t('Questions', 'Questions'),
          width: 90,
          end: true,
          cell: (_, row) => Cell('${row.list('questions').length}'),
        ),
        Col(label: t('Status', 'Statut'), width: 150, from: 520, cell: (_, row) => _pill(row, t)),
      ],
      csvName: 'family-questionnaires',
      csv: [
        (t('Title', 'Titre'), (r) => r['title']),
        (t('Description', 'Description'), (r) => r['description']),
        (
          t('Questions', 'Questions'),
          (r) => [for (final q in r.list('questions')) q['label']].join(' | '),
        ),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return bench.action == 'new' && manages ? _form(context, bench, null) : null;
        }
        if (row == null) return MissingRecord(bench);
        if (bench.action == 'edit' && manages && row['archivedAt'] == null) {
          return _form(context, bench, row);
        }
        return _view(context, bench, row, manages && row['archivedAt'] == null);
      },
    );
  }

  Widget _pill(Json row, String Function(String, String) t) => row['archivedAt'] != null
      ? StatusPill(t('Archived', 'Archivé'))
      : row.on('isDefault')
      ? StatusPill(t('Suggested first', 'Proposé en premier'), tone: Tone.primary)
      : StatusPill(t('Ready', 'Prêt'), tone: Tone.ok);

  Widget _view(BuildContext context, Bench bench, Json row, bool edits) {
    final t = context.t;
    final session = context.session;
    return Inspector(
      cards: true,
      title: row.s('title'),
      subtitle: row.opt('description') == null ? null : Text(row.s('description')),
      onClose: bench.close,
      status: [_pill(row, t)],
      actions: [
        if (edits) ...[
          FilledButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
          TextButton(
            onPressed: () async {
              final sure = await confirm(
                context,
                title: t('Archive this questionnaire?', 'Archiver ce questionnaire ?'),
                detail: t(
                  'New campaigns can no longer use it. Existing campaigns keep their questions.',
                  'Les nouvelles campagnes ne pourront plus l’utiliser. Les campagnes existantes gardent leurs questions.',
                ),
                action: t('Archive', 'Archiver'),
                danger: true,
              );
              if (!sure || !context.mounted) return;
              final gone = await runNow(
                context,
                () => session.run('archive-family-feedback-template', {
                  'id': row.id,
                }, touches: _topics),
                done: t('Archived.', 'Archivé.'),
              );
              if (gone) bench.close();
            },
            child: Text(t('Archive', 'Archiver')),
          ),
        ],
      ],
      child: SectionCard(
        t('Questions', 'Questions'),
        children: [
          Ruled(gap: 0, [
            for (final (i, q) in row.list('questions').indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text('${i + 1}.', style: TextStyle(color: context.ed.muted)),
                    ),
                    Expanded(child: TwoLine(q.s('label'), q.opt('description'))),
                  ],
                ),
              ),
          ]),
          Text(
            row.on('allowComment')
                ? t(
                    'Families can also leave a comment.',
                    'Les familles peuvent aussi laisser un commentaire.',
                  )
                : t('No free comment.', 'Pas de commentaire libre.'),
            style: context.type.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _form(BuildContext context, Bench bench, Json? row) {
    final t = context.t;
    final session = context.session;
    return FormPanel.on(
      bench,
      key: ValueKey(row?.id),
      title: row == null ? t('New questionnaire', 'Nouveau questionnaire') : t('Edit', 'Modifier'),
      submit: row == null ? t('Create', 'Créer') : t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: false,
      items: [
        TextItem('title', t('Title', 'Titre'), initial: row?.s('title') ?? '', max: 160),
        TextItem(
          'description',
          t('Description', 'Description'),
          initial: row?.s('description') ?? '',
          required: false,
          lines: 2,
        ),
        CustomItem(
          'questions',
          t('Questions', 'Questions'),
          help: t(
            'Families answer each one with a rating.',
            'Les familles répondent à chacune par une note.',
          ),
          initial: [
            for (final q in row?.list('questions') ?? const <Json>[])
              {'id': q.id, 'label': q.s('label'), 'description': q.s('description')},
            if (row == null) {'id': newUuid(), 'label': '', 'description': ''},
          ],
          check: (value) {
            final items = (value! as List).cast<Json>();
            return items.isEmpty
                ? t('Add at least one question.', 'Ajoutez au moins une question.')
                : items.any((q) => q.s('label').trim().isEmpty)
                ? t('Every question needs its text.', 'Chaque question doit avoir un texte.')
                : null;
          },
          builder: (context, value, onChanged, _) =>
              _Questions((value! as List).cast<Json>(), onChanged),
        ),
        ToggleItem(
          'comment',
          t('Let families leave a comment', 'Laisser les familles commenter'),
          initial: row?['allowComment'] as bool? ?? true,
        ),
        ToggleItem(
          'first',
          t('Suggest it first in new campaigns', 'Le proposer en premier dans les campagnes'),
          initial: row?['isDefault'] as bool? ?? false,
        ),
      ],
      onSubmit: (values) => session.run(
        row == null ? 'create-family-feedback-template' : 'update-family-feedback-template',
        {
          'id': row?.id ?? values.s(PanelForm.identity),
          'title': values.s('title'),
          if (row != null || values.opt('description') != null)
            'description': values.opt('description'),
          'allowComment': values['comment'],
          'isDefault': values['first'],
          'questions': [
            for (final (i, q) in (values['questions']! as List).cast<Json>().indexed)
              {
                'id': q.id,
                'order': i + 1,
                'label': q.s('label').trim(),
                if (q.s('description').trim().isNotEmpty) 'description': q.s('description').trim(),
              },
          ],
        },
        touches: _topics,
      ),
    );
  }
}

class _Questions extends StatelessWidget {
  const _Questions(this.items, this.onChanged);
  final List<Json> items;
  final ValueChanged<Object?> onChanged;

  void _set(int i, String key, String value) => onChanged([
    for (final (j, q) in items.indexed) j == i ? {...q, key: value} : q,
  ]);

  void _move(int from, int to) {
    final next = [...items];
    next.insert(to, next.removeAt(from));
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: _move,
          children: [
            for (final (i, q) in items.indexed)
              Padding(
                key: ValueKey(q.id),
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 12, Gap.sm, 12),
                        child: Icon(Icons.drag_indicator, size: 18, color: context.ed.muted),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        spacing: 6,
                        children: [
                          TextFormField(
                            initialValue: q.s('label'),
                            maxLines: null,
                            decoration: InputDecoration(
                              labelText: t('Question ${i + 1}', 'Question ${i + 1}'),
                            ),
                            onChanged: (text) => _set(i, 'label', text),
                          ),
                          TextFormField(
                            initialValue: q.s('description'),
                            maxLines: null,
                            decoration: InputDecoration(
                              labelText: t('Explanation (optional)', 'Précision (facultative)'),
                            ),
                            onChanged: (text) => _set(i, 'description', text),
                          ),
                        ],
                      ),
                    ),
                    MenuAnchor(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: i == 0 ? null : () => _move(i, i - 1),
                          child: Text(t('Move up', 'Monter')),
                        ),
                        MenuItemButton(
                          onPressed: i == items.length - 1 ? null : () => _move(i, i + 1),
                          child: Text(t('Move down', 'Descendre')),
                        ),
                        MenuItemButton(
                          onPressed: items.length == 1
                              ? null
                              : () => onChanged([...items]..removeAt(i)),
                          child: Text(t('Remove', 'Retirer')),
                        ),
                      ],
                      builder: (context, menu, _) => IconButton(
                        tooltip: t('Question ${i + 1}: more', 'Question ${i + 1} : plus'),
                        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                        icon: const Icon(Icons.more_vert, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: items.length >= _limit
                ? null
                : () => onChanged([
                    ...items,
                    {'id': newUuid(), 'label': '', 'description': ''},
                  ]),
            icon: const Icon(Icons.add, size: 18),
            label: Text(
              items.length >= _limit
                  ? t('$_limit questions at most', '$_limit questions au maximum')
                  : t('Add a question', 'Ajouter une question'),
            ),
          ),
        ),
      ],
    );
  }
}
