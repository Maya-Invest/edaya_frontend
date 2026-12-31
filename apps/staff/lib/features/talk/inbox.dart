import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';

/// What the school sent to this person: announcements and automatic notices.
/// Conversations with families have their own page.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  static bool _mayMark(Workspace work) =>
      work.scopes('PERSONAL_COMMUNICATIONS_READ').any((scope) => scope is SchoolGrantScope);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    return ListBench(
      base: '/account/inbox',
      title: t('My inbox', 'Ma boîte'),
      description: t(
        'Announcements and notices addressed to you',
        'Annonces et avis qui vous sont adressés',
      ),
      byPath: true,
      panelWidth: 560,
      topics: const ['inbox'],
      load: (query) => _Mail(work).page(query),
      search: t('Search your messages', 'Rechercher dans vos messages'),
      labelOf: (row) =>
          '${row.s('title')}, ${_unread(row) ? t('unread', 'non lu') : t('read', 'lu')}',
      emptyTitle: t('Nothing for you yet', 'Rien pour vous pour le moment'),
      emptyDetail: t(
        'Announcements addressed to staff and notices about your work arrive here.',
        'Les annonces adressées au personnel et les avis liés à votre travail arrivent ici.',
      ),
      actions: (context, bench, page) {
        final unread = [...?page?.items.where(_unread)];
        return [
          if (unread.length > 1 && _mayMark(work))
            AsyncButton(
              label: t(
                'Mark these ${unread.length} as read',
                'Marquer ces ${unread.length} comme lus',
              ),
              onPressed: () {
                final session = context.session;
                return runNow(context, () async {
                  try {
                    for (final row in unread) {
                      await work.client.markDeliveryRead({'deliveryId': row.id});
                    }
                  } finally {
                    session.touch(const ['inbox']);
                  }
                }, done: t('Marked as read', 'Marqués comme lus'));
              },
            ),
        ];
      },
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Read or not', 'Lecture'),
          value: bench.filterOrNull('status'),
          options: {'unread': t('Unread', 'Non lus'), 'read': t('Read', 'Lus')},
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
        ChoiceFilter<String>(
          label: t('Kind', 'Nature'),
          value: bench.filterOrNull('type'),
          options: {
            'announcement': t('Announcements', 'Annonces'),
            'notification': t('Automatic notices', 'Avis automatiques'),
          },
          onChanged: (value) => bench.setFilter({'type': value}),
        ),
      ],
      leading: (context, row) => _Dot(_unread(row)),
      columns: [
        Col(
          label: t('Message', 'Message'),
          flex: 4,
          cell: (_, row) => TwoLine(row.s('title'), row.s('body').replaceAll(RegExp(r'\s+'), ' ')),
        ),
        Col(label: t('From', 'De'), flex: 2, from: 640, cell: (_, row) => Cell(_sender(row, t))),
        Col(
          label: t('Received', 'Reçu'),
          width: 150,
          from: 480,
          cell: (_, row) => Cell(lang.ago(_received(row))),
        ),
      ],
      panel: (context, bench, id, row) => id == null
          ? null
          : Reads<({Json row, bool marked})>(
              key: ValueKey(id),
              load: () => _open(context, id, row),
              waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
              failed: (context, error, retry) => ReadFailure(bench, error, retry),
              builder: (context, letter) => _Letter(bench, letter.row, marked: letter.marked),
            ),
    );
  }

  /// Opening a message is reading it. When that cannot be recorded the message
  /// still opens and stays unread.
  static Future<({Json row, bool marked})> _open(BuildContext context, String id, Json? row) async {
    final session = context.session;
    final work = context.work;
    final letter = row ?? await _Mail(work).one(id);
    if (!_unread(letter) || !_mayMark(work)) return (row: letter, marked: !_unread(letter));
    try {
      await session.run('mark-delivery-read', {'deliveryId': id}, touches: const ['inbox']);
      return (row: letter, marked: true);
    } catch (_) {
      return (row: letter, marked: false);
    }
  }
}

bool _unread(Json row) => row['status'] == 'sent';
String? _received(Json row) => row.opt('sentAt') ?? row.opt('createdAt');
String _sender(Json row, Translate t) =>
    row.opt('sender') ??
    (row['announcementId'] == null
        ? t('Automatic notice', 'Avis automatique')
        : t('The school', 'L’établissement'));

class _Dot extends StatelessWidget {
  const _Dot(this.on);
  final bool on;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 10,
    child: on ? Icon(Icons.circle, size: 9, color: context.ed.primary) : null,
  );
}

class _Letter extends StatelessWidget {
  const _Letter(this.bench, this.row, {required this.marked});
  final Bench bench;
  final Json row;
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    return Inspector(
      cards: true,
      title: row.s('title'),
      subtitle: Text(
        [_sender(row, t), lang.dateTime(schoolTime(work, _received(row)))].join(' · '),
      ),
      onClose: bench.close,
      actions: [
        if (row['announcement'] == true)
          OutlinedButton(
            onPressed: () => context.nav.open(
              '/school/announcements/${Uri.encodeComponent(row.s('announcementId'))}',
            ),
            child: Text(t('Open the announcement', 'Ouvrir l’annonce')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            null,
            children: [
              SelectableText(row.s('body'), style: context.type.bodyLarge!.copyWith(height: 1.55)),
            ],
          ),
          if (!marked && InboxPage._mayMark(work)) ...[
            Notice(
              t(
                'This message is still counted as unread.',
                'Ce message reste compté comme non lu.',
              ),
              action: AsyncButton(
                label: t('Mark as read', 'Marquer comme lu'),
                onPressed: () => runNow(
                  context,
                  () => context.session.run(
                    'mark-delivery-read',
                    {'deliveryId': row.id},
                    touches: const ['inbox'],
                  ),
                  done: t('Marked as read', 'Marqué comme lu'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Json _mine(Workspace work) => {
  'subjectId': work.account.id,
  'recipientKind': 'staff',
  'recipientId': work.member.actor,
};

/// What this person has not read yet. Conversations are counted on their own.
Json unreadMail(Workspace work) => {
  ..._mine(work),
  'status': 'sent',
  r'$or': [
    {
      'eventKey': {r'$exists': false},
    },
    {
      'eventKey': {r'$ne': 'conversation.message'},
    },
  ],
};

class _Mail {
  const _Mail(this.work);
  final Workspace work;

  Future<ListPage> page(ListQuery query) async {
    final where = {
      ..._mine(work),
      r'$and': [
        {
          r'$or': [
            {
              'eventKey': {r'$exists': false},
            },
            {
              'eventKey': {r'$ne': 'conversation.message'},
            },
          ],
        },
        if (query.text.isNotEmpty)
          {
            r'$or': [
              for (final key in const ['title', 'body'])
                {
                  key: {r'$contains': query.text},
                },
            ],
          },
      ],
      'status': switch (query['status']) {
        'unread' => 'sent',
        'read' => 'read',
        _ => {
          r'$in': ['sent', 'read'],
        },
      },
      if (query['type'] case final type?) 'announcementId': {r'$exists': type == 'announcement'},
    };
    final deliveries = work.client.messageDeliveries;
    final (rows, count) = await (
      deliveries.list({
        ...where,
        r'$orderBy': [
          for (final key in const ['sentAt', 'createdAt', 'id'])
            {'field': key, 'direction': 'desc'},
        ],
        r'$limit': pageSize,
        r'$offset': query.offset,
      }),
      deliveries.count(where),
    ).wait;
    rows.forEach(_check);
    final total = count.i('count');
    return ListPage(
      await _named(rows),
      offset: query.offset,
      total: total,
      more: rows.isNotEmpty && query.offset + rows.length < total,
    );
  }

  Future<Json> one(String id) async {
    final row = await work.client.messageDeliveries.get(id);
    _check(row);
    return (await _named([row])).single;
  }

  /// A message of someone else is never shown, whatever the answer holds.
  void _check(Json row) {
    if (row['schoolId'] != work.schoolId || _mine(work).entries.any((e) => row[e.key] != e.value)) {
      throw ApiError(403, null);
    }
  }

  /// Adds who wrote each announcement, when this person may see it.
  Future<List<Json>> _named(List<Json> rows) async {
    final ids = {for (final row in rows) ?row.opt('announcementId')};
    if (ids.isEmpty) return rows;
    Future<Map<String, Json>> by(EntityResource source, Set<String> keys) async {
      if (keys.isEmpty) return const {};
      final found = await source.list({
        'id': {r'$in': keys.toList()},
        r'$limit': keys.length,
      });
      return {for (final row in found) row.id: row};
    }

    var announcements = const <String, Json>{};
    var authors = const <String, Json>{};
    try {
      announcements = await by(work.client.announcements, ids);
      authors = await by(work.client.staffMembers, {
        for (final row in announcements.values) ?row.opt('createdBy'),
      });
    } on ApiError catch (error) {
      // Names are a help. Without the right to read them the message stands.
      if (error.status == 401) rethrow;
    }
    return [
      for (final row in rows)
        if (row['announcementId'] == null)
          row
        else
          {
            ...row,
            'announcement': announcements.containsKey(row['announcementId']),
            if (authors[announcements[row['announcementId']]?['createdBy']] case final author?)
              'sender': personName(author),
          },
    ];
  }
}
