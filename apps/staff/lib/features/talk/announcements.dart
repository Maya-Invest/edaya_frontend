import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'audience.dart';

String _stage(String? key, Translate t) => switch (key) {
  'published' => t('Published', 'Publiée'),
  'archived' => t('Archived', 'Archivée'),
  _ => t('Draft', 'Brouillon'),
};

String _priority(String? key, Translate t) => switch (key) {
  'urgent' => t('Urgent', 'Urgente'),
  'important' => t('Important', 'Importante'),
  _ => t('Normal', 'Normale'),
};

bool _school(Workspace work, String permission) =>
    work.scopes(permission).any((scope) => scope is SchoolGrantScope);

/// The day an announcement counts from: when it went out, or when it was begun.
String? _when(Json row) => row.opt('publishedAt') ?? row.opt('createdAt');

List<Json> _targets(Json row) => row.list('targets');

/// Announcements with their recipients, the latest first.
Future<List<Json>> _announcements(Workspace work) async {
  final (found, targets) = await (
    work.client.announcements.listAll({'schoolId': work.schoolId}),
    work.client.announcementTargets.listAll(),
  ).wait;
  final by = <String, List<Json>>{};
  for (final target in targets) {
    by.putIfAbsent(target.s('announcementId'), () => []).add(target);
  }
  return [
    for (final row in found)
      if (row['schoolId'] == work.schoolId)
        {
          ...row,
          'status': row.opt('status') ?? (row['publishedAt'] == null ? 'draft' : 'published'),
          'targets': by[row.id] ?? const <Json>[],
        },
  ]..sort((a, b) => (_when(b) ?? '').compareTo(_when(a) ?? ''));
}

/// What the school tells families, staff and students.
class AnnouncementsPage extends StatelessWidget {
  const AnnouncementsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final manage = _school(work, 'COMMUNICATION_DRAFT_MANAGE');
    final all = _school(work, 'COMMUNICATION_READ');
    return ListBench(
      base: '/school/announcements',
      title: t('Announcements', 'Annonces'),
      byPath: true,
      panelWidth: 600,
      topics: const ['announcements'],
      load: (query) async => ListPage.all(
        await _announcements(work),
        query,
        search: (row) => [row['title'], row['content']],
        where: (row) =>
            (query['status'] ?? row['status']) == row['status'] &&
            (query['priority'] ?? row['priority'] ?? 'normal') == (row['priority'] ?? 'normal') &&
            (query['to'] == null || _targets(row).any((x) => x['targetKind'] == query['to'])),
      ),
      search: t('Search announcements', 'Rechercher une annonce'),
      labelOf: (row) => row.s('title'),
      emptyIcon: Icons.campaign_outlined,
      emptyTitle: t('No announcement yet', 'Aucune annonce pour le moment'),
      emptyDetail: manage
          ? t(
              'Write one, choose who receives it, then publish when it is ready.',
              'Rédigez-la, choisissez ses destinataires, puis publiez-la quand elle est prête.',
            )
          : null,
      emptyAction: !manage
          ? null
          : (_, bench) => FilledButton(
              onPressed: bench.create,
              child: Text(t('Write an announcement', 'Rédiger une annonce')),
            ),
      actions: (context, bench, _) => [
        if (manage)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(t('Write', 'Rédiger')),
          ),
      ],
      filters: (context, bench) => [
        if (all)
          ChoiceFilter<String>(
            label: t('Status', 'Statut'),
            value: bench.filterOrNull('status'),
            options: {
              for (final key in const ['draft', 'published', 'archived']) key: _stage(key, t),
            },
            onChanged: (value) => bench.setFilter({'status': value}),
          ),
        if (all)
          ChoiceFilter<String>(
            label: t('Sent to', 'Destinataires'),
            value: bench.filterOrNull('to'),
            options: {
              for (final kind in const [...groupKinds, 'grade_level', 'class_group'])
                kind: groupName(kind, t),
            },
            onChanged: (value) => bench.setFilter({'to': value}),
          ),
        ChoiceFilter<String>(
          label: t('Priority', 'Priorité'),
          value: bench.filterOrNull('priority'),
          options: {
            for (final key in const ['urgent', 'important', 'normal']) key: _priority(key, t),
          },
          onChanged: (value) => bench.setFilter({'priority': value}),
        ),
      ],
      columns: [
        Col(
          label: t('Announcement', 'Annonce'),
          flex: 4,
          cell: (_, row) =>
              TwoLine(row.s('title'), row.s('content').replaceAll(RegExp(r'\s+'), ' ')),
        ),
        Col(
          label: t('For', 'Pour'),
          flex: 2,
          from: 640,
          cell: (_, row) => Cell(_reach(_targets(row), t)),
        ),
        Col(
          label: t('Priority', 'Priorité'),
          width: 116,
          from: 760,
          cell: (_, row) => _Priority(row),
        ),
        if (all)
          Col(label: t('Status', 'Statut'), width: 116, from: 480, cell: (_, row) => _Stage(row)),
        Col(
          label: t('Date', 'Date'),
          width: 116,
          from: 560,
          cell: (_, row) => Cell(lang.date(schoolTime(work, _when(row)))),
        ),
      ],
      csvName: 'announcements',
      csv: [
        (t('Subject', 'Objet'), (r) => r['title']),
        (t('Status', 'Statut'), (r) => _stage(r.opt('status'), t)),
        (t('Priority', 'Priorité'), (r) => _priority(r.opt('priority'), t)),
        (t('Date', 'Date'), (r) => schoolTime(work, _when(r))),
        (t('For', 'Pour'), (r) => _reach(_targets(r), t)),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          if (bench.action != 'new' || !manage) return null;
          final from = bench.subject;
          return from == null ? _Compose(bench, null, const {}) : _again(bench, from);
        }
        if (row == null) {
          // The whole list is loaded, so an absent record is really absent
          // unless a filter hides it.
          return Reads<Json>(
            key: ValueKey(id),
            topics: const ['announcements'],
            load: () => _one(work, id),
            waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
            failed: (context, error, retry) => ReadFailure(bench, error, retry),
            builder: (context, found) => _panel(context, bench, found, manage: manage),
          );
        }
        return _panel(context, bench, row, manage: manage);
      },
    );
  }

  static Future<Json> _one(Workspace work, String id) async =>
      (await _announcements(work)).where((row) => row.id == id).firstOrNull ??
      (throw ApiError(404, null));

  static Widget _panel(BuildContext context, Bench bench, Json row, {required bool manage}) {
    final work = context.work;
    final t = context.lang.t;
    final book = context.book;
    final draft = row['status'] == 'draft';
    return Reads<Audience>(
      key: ValueKey((row.id, bench.action, _targets(row).map(audienceKey).join(','))),
      load: () => nameAudience(work, book, _targets(row), t),
      waiting: Inspector(title: row.s('title'), onClose: bench.close, child: const LoadingState()),
      failed: (context, error, retry) => ReadFailure(bench, error, retry),
      builder: (context, audience) => switch (bench.action) {
        'edit' when manage && draft => _Compose(bench, row, audience),
        'publish' when draft && audience.isNotEmpty && maySend(work, audience.keys) => _Publish(
          bench,
          row,
          audience,
        ),
        'archive' when manage && row['status'] == 'published' => _Archive(bench, row),
        'remove' when manage && draft => _Remove(bench, row),
        _ => _Announcement(bench, row, audience, manage: manage),
      },
    );
  }

  static Widget _again(Bench bench, String id) => Builder(
    builder: (context) => FormRead<(Json, Audience)>(
      bench,
      load: () async {
        final work = context.work;
        final t = context.lang.t;
        final book = context.book;
        final row = await _one(work, id);
        return (row, await nameAudience(work, book, _targets(row), t));
      },
      builder: (context, from) => _Compose(bench, null, from.$2, from: from.$1),
    ),
  );
}

/// "All families", or how many classes and people.
String _reach(List<Json> targets, Translate t) {
  final groups = [
    for (final kind in groupKinds)
      if (targets.any((row) => row['targetKind'] == kind)) groupName(kind, t),
  ];
  int count(Set<String> kinds) => targets.where((row) => kinds.contains(row['targetKind'])).length;
  final levels = count(const {'grade_level'});
  final classes = count(const {'class_group'});
  final people = count(const {'staff_member', 'guardian', 'student'});
  final parts = [
    ...groups,
    if (levels > 0) levels == 1 ? t('1 level', '1 niveau') : t('$levels levels', '$levels niveaux'),
    if (classes > 0)
      classes == 1 ? t('1 class', '1 classe') : t('$classes classes', '$classes classes'),
    if (people > 0)
      people == 1 ? t('1 person', '1 personne') : t('$people people', '$people personnes'),
  ];
  return parts.isEmpty ? t('Nobody yet', 'Personne encore') : parts.join(', ');
}

class _Stage extends StatelessWidget {
  const _Stage(this.row);
  final Json row;

  @override
  Widget build(BuildContext context) => StatusPill(
    _stage(row.opt('status'), context.t),
    tone: switch (row['status']) {
      'published' => Tone.ok,
      'archived' => Tone.neutral,
      _ => Tone.info,
    },
  );
}

class _Priority extends StatelessWidget {
  const _Priority(this.row);
  final Json row;

  @override
  Widget build(BuildContext context) => switch (row['priority']) {
    'urgent' => StatusPill(_priority('urgent', context.t), tone: Tone.danger),
    'important' => StatusPill(_priority('important', context.t), tone: Tone.warn),
    _ => Cell(_priority('normal', context.t)),
  };
}

class _Announcement extends StatelessWidget {
  const _Announcement(this.bench, this.row, this.audience, {required this.manage});
  final Bench bench;
  final Json row;
  final Audience audience;
  final bool manage;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final draft = row['status'] == 'draft';
    final sends = maySend(work, audience.keys);
    final until = schoolTime(work, row.opt('expiresAt'));
    return Inspector(
      cards: true,
      title: row.s('title'),
      onClose: bench.close,
      status: [
        _Stage(row),
        if (row.opt('priority') case final level? when level != 'normal') _Priority(row),
      ],
      actions: [
        if (draft && sends && audience.isNotEmpty)
          FilledButton(onPressed: () => bench.act('publish'), child: Text(t('Publish', 'Publier'))),
        if (manage && draft)
          OutlinedButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
        if (manage && row['status'] == 'published')
          OutlinedButton(
            onPressed: () => bench.act('archive'),
            child: Text(t('Archive', 'Archiver')),
          ),
        if (manage)
          TextButton(
            onPressed: () => bench.create(on: row.id),
            child: Text(t('Reuse', 'Réutiliser')),
          ),
        if (manage && draft)
          TextButton(onPressed: () => bench.act('remove'), child: Text(t('Delete', 'Supprimer'))),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (draft && audience.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'Choose who receives it before publishing.',
                  'Choisissez ses destinataires avant de la publier.',
                ),
                tone: Tone.warn,
              ),
            )
          else if (draft && !sends)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'You can prepare this announcement. Someone allowed to send to these recipients has to publish it.',
                  'Vous pouvez préparer cette annonce. Une personne autorisée à écrire à ces destinataires doit la publier.',
                ),
              ),
            ),
          SectionCard(
            t('Message', 'Message'),
            children: [
              SelectableText(
                row.s('content'),
                style: context.type.bodyLarge!.copyWith(height: 1.55),
              ),
            ],
          ),
          if (audience.isNotEmpty)
            SectionCard(
              t('For', 'Pour'),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final name in audience.values) StatusPill(name)],
                ),
              ],
            ),
          SectionCard(
            t('Dates', 'Dates'),
            children: [
              Facts([
                if (row.opt('publishedAt') case final at?)
                  (t('Published', 'Publiée'), lang.dateTime(schoolTime(work, at)))
                else
                  (t('Begun', 'Commencée'), lang.dateTime(schoolTime(work, row.opt('createdAt')))),
                if (until != null) (t('Shown until', 'Affichée jusqu’au'), lang.date(until)),
              ]),
            ],
          ),
          if (!draft && _school(work, 'COMMUNICATION_READ'))
            SectionCard(
              t('Who received it', 'Qui l’a reçue'),
              children: [
                Reads<List<Json>>(
                  key: ValueKey(row.id),
                  topics: const ['announcements'],
                  load: () => work.client.messageDeliveries.listAll({'announcementId': row.id}),
                  builder: (context, sent) => _Receipts(sent),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Who received an announcement and who opened it.
class _Receipts extends StatefulWidget {
  const _Receipts(this.sent);
  final List<Json> sent;

  @override
  State<_Receipts> createState() => _ReceiptsState();
}

class _ReceiptsState extends State<_Receipts> with LevitStateMixin {
  late final _only = own(''.lx);
  late final _shown = own(20.lx);

  static String _of(Json row) => switch (row['status']) {
    'read' => 'read',
    'failed' || 'cancelled' => 'failed',
    'pending' => 'pending',
    _ => 'sent',
  };

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    if (widget.sent.isEmpty) {
      return Text(
        t(
          'Nobody received it: no recipient has an active account.',
          'Personne ne l’a reçue : aucun destinataire n’a de compte actif.',
        ),
      );
    }
    final counts = <String, int>{};
    for (final row in widget.sent) {
      counts.update(_of(row), (n) => n + 1, ifAbsent: () => 1);
    }
    final labels = {
      'read': t('Read', 'Lue'),
      'sent': t('Not read yet', 'Pas encore lue'),
      'pending': t('Being sent', 'En cours d’envoi'),
      'failed': t('Not delivered', 'Non remise'),
    };
    final rows = [
      for (final row in widget.sent)
        if (_only().isEmpty || _of(row) == _only()) row,
    ];
    final page = rows.take(_shown()).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilterChip(
              label: Text('${t('All', 'Tous')} ${lang.number(widget.sent.length)}'),
              selected: _only().isEmpty,
              onSelected: (_) => _only.value = '',
            ),
            for (final e in labels.entries)
              if (counts[e.key] case final count?)
                FilterChip(
                  label: Text('${e.value} ${lang.number(count)}'),
                  selected: _only() == e.key,
                  onSelected: (on) => _only.value = on ? e.key : '',
                ),
          ],
        ),
        const SizedBox(height: Gap.sm),
        Reads<Map<String, String>>(
          key: ValueKey((_only(), page.length)),
          load: () async {
            final kinds = <String, Set<String>>{};
            for (final row in page) {
              if (row.opt('recipientId') case final id?) {
                kinds.putIfAbsent(row.s('recipientKind'), () => {}).add(id);
              }
            }
            return {for (final e in kinds.entries) ...await peopleOf(work, e.key, e.value)};
          },
          builder: (context, names) => Column(
            children: [
              Ruled(gap: 0, [
                for (final row in page)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            names[row['recipientId']] ??
                                switch (row['recipientKind']) {
                                  'guardian' => t('A guardian', 'Un responsable'),
                                  'student' => t('A student', 'Un élève'),
                                  _ => t('A staff member', 'Un membre du personnel'),
                                },
                          ),
                        ),
                        Text(switch (_of(row)) {
                          'read' => lang.dateTime(schoolTime(work, row.opt('readAt'))),
                          final other => labels[other]!,
                        }, style: context.type.bodySmall),
                      ],
                    ),
                  ),
              ]),
            ],
          ),
        ),
        if (rows.length > page.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _shown.value += 50,
              child: Text(t('Show more', 'Afficher la suite')),
            ),
          ),
      ],
    );
  });
}

class _Compose extends StatefulWidget {
  const _Compose(this.bench, this.row, this.audience, {this.from});
  final Bench bench;

  /// The draft being edited. Null for a new one.
  final Json? row;
  final Audience audience;

  /// The announcement a new one starts from.
  final Json? from;

  @override
  State<_Compose> createState() => _ComposeState();
}

class _ComposeState extends State<_Compose> {
  String? _saved;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    final work = context.work;
    final _Compose(:bench, :row, :audience, :from) = widget;
    final base = row ?? from;
    final today = schoolToday(work);
    return FormPanel.on(
      bench,
      title: row == null
          ? t('New announcement', 'Nouvelle annonce')
          : t('Edit the draft', 'Modifier le brouillon'),
      submit: t('Save the draft', 'Enregistrer le brouillon'),
      done: t(
        'Draft saved. Publish it when it is ready.',
        'Brouillon enregistré. Publiez-le quand il est prêt.',
      ),
      draft: 'announcement-${row?.id ?? from?.id ?? 'new'}',
      allowUnchanged: row == null,
      items: [
        TextItem('title', t('Subject', 'Objet'), initial: base?.s('title') ?? '', max: 200),
        TextItem('content', t('Message', 'Message'), initial: base?.s('content') ?? '', lines: 8),
        CustomItem(
          'audience',
          t('Who receives it', 'Destinataires'),
          initial: audience,
          help: t(
            'Search a class, a level or a person. You can also decide later.',
            'Cherchez une classe, un niveau ou une personne. Vous pouvez aussi décider plus tard.',
          ),
          builder: (context, value, onChanged, _) => AudienceField(
            value: Map<String, String>.from(value as Map? ?? const {}),
            onChanged: onChanged,
          ),
        ),
        ChoiceItem(
          'priority',
          t('Priority', 'Priorité'),
          initial: base?.opt('priority') ?? 'normal',
          options: {
            for (final key in const ['normal', 'important', 'urgent']) key: _priority(key, t),
          },
        ),
        DateItem(
          'until',
          t('Show until', 'Afficher jusqu’au'),
          initial: row == null
              ? ''
              : (schoolTime(work, row.opt('expiresAt')) ?? '').split('T').first,
          required: false,
          first: today,
          help: t(
            'After this day it leaves the apps. Leave empty to keep it.',
            'Après ce jour, elle disparaît des applications. Laissez vide pour la garder.',
          ),
        ),
      ],
      onSubmit: (values) async {
        final id = row?.id ?? 'ann-${values.s(PanelForm.identity)}';
        final until = values.opt('until');
        final fields = {
          'title': values.s('title').trim(),
          'content': values.s('content').trim(),
          'priority': values['priority'],
          if (until != null)
            'expiresAt': schoolInstant(work, until, '23:59').toIso8601String()
          else if (row?.opt('expiresAt') != null)
            'expiresAt': null,
        };
        // Saving the same draft again only repeats it, so a lost answer is
        // safe to retry.
        if (row == null) {
          await session.run('create-announcement', {
            ...fields,
            'id': id,
            'schoolId': work.schoolId,
            'createdBy': work.member.actor,
          });
        } else {
          await session.run('update-announcement', {...fields, 'announcementId': id});
        }
        final wanted = Map<String, String>.from(values['audience'] as Map? ?? const {}).keys;
        final saved = [
          for (final target in await work.client.announcementTargets.listAll())
            if (target['announcementId'] == id) target,
        ];
        final there = {for (final target in saved) audienceKey(target)};
        for (final key in wanted) {
          if (there.contains(key)) continue;
          final (:kind, id: whom) = audienceTarget(key);
          await session.run('add-target', {
            'id': 'tgt-${session.idFor('$id/$key')}',
            'announcementId': id,
            'targetKind': kind,
            'targetId': ?whom,
          });
        }
        for (final target in saved) {
          if (wanted.contains(audienceKey(target))) continue;
          await session.run('remove-announcement-target', {'announcementTargetId': target.id});
        }
        session.touch(const ['announcements']);
        _saved = id;
      },
      onDone: () => bench.openId(_saved!),
    );
  }
}

class _Publish extends StatelessWidget {
  const _Publish(this.bench, this.row, this.audience);
  final Bench bench;
  final Json row;
  final Audience audience;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    return FormPanel.on(
      bench,
      title: t('Publish this announcement?', 'Publier cette annonce ?'),
      subtitle: Text(row.s('title')),
      submit: t('Publish now', 'Publier maintenant'),
      done: t('Announcement published', 'Annonce publiée'),
      items: [
        ViewItem(
          (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('It goes now to:', 'Elle part maintenant vers :')),
              const SizedBox(height: Gap.sm),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in audience.values) StatusPill(name, tone: Tone.primary),
                ],
              ),
            ],
          ),
        ),
        NoteItem(
          t(
            'They are notified straight away. The text cannot be changed afterwards.',
            'Ils sont prévenus immédiatement. Le texte ne pourra plus être modifié.',
          ),
        ),
      ],
      onSubmit: (_) => session.run(
        'publish-announcement',
        {'announcementId': row.id},
        touches: const ['announcements', 'inbox'],
      ),
    );
  }
}

class _Archive extends StatelessWidget {
  const _Archive(this.bench, this.row);
  final Bench bench;
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    return FormPanel.on(
      bench,
      title: t('Archive this announcement?', 'Archiver cette annonce ?'),
      subtitle: Text(row.s('title')),
      submit: t('Archive', 'Archiver'),
      done: t('Announcement archived', 'Annonce archivée'),
      items: [
        NoteItem(
          t(
            'It leaves the list of current announcements. Messages already received stay with their readers.',
            'Elle quitte les annonces en cours. Les messages déjà reçus restent chez leurs destinataires.',
          ),
        ),
      ],
      onSubmit: (_) => session.run(
        'archive-announcement',
        {'announcementId': row.id},
        touches: const ['announcements'],
      ),
    );
  }
}

class _Remove extends StatelessWidget {
  const _Remove(this.bench, this.row);
  final Bench bench;
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    final work = context.work;
    return FormPanel.on(
      bench,
      title: t('Delete this draft?', 'Supprimer ce brouillon ?'),
      subtitle: Text(row.s('title')),
      submit: t('Delete', 'Supprimer'),
      done: t('Draft deleted', 'Brouillon supprimé'),
      danger: true,
      items: [
        NoteItem(
          t(
            'Nobody received it. This cannot be undone.',
            'Personne ne l’a reçu. Cette action est définitive.',
          ),
          tone: Tone.warn,
        ),
      ],
      onSubmit: (_) async {
        // Read again, so a retry after a lost answer starts where it stopped.
        final current = (await _announcements(work)).where((r) => r.id == row.id).firstOrNull;
        if (current != null) {
          for (final target in _targets(current)) {
            await session.run('remove-announcement-target', {'announcementTargetId': target.id});
          }
          await session.run('remove-announcement', {'announcementId': row.id});
        }
        session.touch(const ['announcements']);
      },
      onDone: bench.close,
    );
  }
}
