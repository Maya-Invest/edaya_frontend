import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/message_text.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import 'delivery_words.dart';
import 'school_event.dart';

const _outcomes = [
  'read',
  'confirmed_delivered',
  'accepted_only',
  'uncertain',
  'failed',
  'skipped',
  'pending',
];

Tone _tone(String? outcome) => switch (outcome) {
  'read' || 'confirmed_delivered' => Tone.ok,
  'accepted_only' => Tone.info,
  'failed' => Tone.danger,
  'uncertain' => Tone.warn,
  _ => Tone.neutral,
};

/// Everything that was sent, to whom, and whether it arrived.
class SentLogPage extends StatelessWidget {
  const SentLogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    String word(String key, String? value) => deliveryWord(key, value, t);
    return ListBench(
      base: '/configuration/notification-log',
      byPath: true,
      title: t('Sent notifications', 'Notifications envoyées'),
      panelWidth: 480,
      search: t('Source key of a message', 'Clé source d’un message'),
      load: (query) async {
        final from = query['from'], to = query['to'];
        final last = to == null ? null : dayOf(to);
        final next = last == null ? null : dayKey(addDays(last, 1));
        final page = await work.client.listNotificationDeliveries({
          'eventKey': ?query['event'],
          'channel': ?query['channel'],
          'outcome': ?query['outcome'],
          'recipientKind': ?query['recipient'],
          if (query.text.isNotEmpty) 'sourceKey': query.text,
          if (from != null) 'from': schoolInstant(work, from, '00:00').toIso8601String(),
          if (next != null)
            'to': schoolInstant(
              work,
              next,
              '00:00',
            ).subtract(const Duration(milliseconds: 1)).toIso8601String(),
          'limit': pageSize,
          'offset': query.offset,
        });
        return ListPage(page.list('items'), offset: query.offset, more: page['nextOffset'] != null);
      },
      labelOf: (row) => row.s('title'),
      emptyTitle: t('Nothing sent yet', 'Aucun envoi pour le moment'),
      emptyIcon: Icons.outgoing_mail,
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Result', 'Résultat'),
          value: bench.filterOrNull('outcome'),
          options: {for (final key in _outcomes) key: word('confirmationShort', key)},
          onChanged: (value) => bench.setFilter({'outcome': value}),
        ),
        ChoiceFilter<String>(
          label: t('Channel', 'Canal'),
          value: bench.filterOrNull('channel'),
          options: {
            for (final key in const ['email', 'sms', 'whatsapp', 'push']) key: methodName(key, t),
          },
          onChanged: (value) => bench.setFilter({'channel': value}),
        ),
        ChoiceFilter<String>(
          label: t('Recipient', 'Destinataire'),
          value: bench.filterOrNull('recipient'),
          options: {
            for (final key in const ['guardian', 'staff', 'teacher', 'student'])
              key: word('recipient', key),
          },
          onChanged: (value) => bench.setFilter({'recipient': value}),
        ),
        ChoiceFilter<String>(
          label: t('What happened', 'Ce qui s’est passé'),
          value: bench.filterOrNull('event'),
          options: {for (final event in SchoolEvent.values) event.key: event.label(t)},
          onChanged: (value) => bench.setFilter({'event': value}),
        ),
        PeriodFilter(
          from: bench.filterOrNull('from'),
          to: bench.filterOrNull('to'),
          onChanged: (from, to) => bench.setFilter({'from': from, 'to': to}),
        ),
      ],
      columns: [
        Col(
          label: t('Message', 'Message'),
          flex: 4,
          cell: (_, row) => TwoLine(row.s('title'), _event(row, t)),
        ),
        Col(
          label: t('Recipient', 'Destinataire'),
          width: 120,
          from: 700,
          cell: (_, row) => Cell(word('recipient', row.opt('recipientKind'))),
        ),
        Col(
          label: t('Sent by', 'Envoyé par'),
          flex: 3,
          cell: (_, row) => Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final c in row.list('channels'))
                StatusPill(
                  '${methodName(c.opt('method') ?? c.s('channel'), t)} · ${word('confirmationShort', c.opt('confirmation'))}',
                  tone: _tone(c.opt('confirmation')),
                ),
              if (row.list('channels').isEmpty) Cell(t('In the app', 'Dans l’application')),
            ],
          ),
        ),
        Col(
          label: t('When', 'Quand'),
          width: 150,
          from: 560,
          cell: (_, row) => Cell(lang.dateTime(row.opt('createdAt'))),
        ),
      ],
      csvName: 'notification-log',
      csv: [
        (t('When', 'Quand'), (r) => r['createdAt']),
        (t('Message', 'Message'), (r) => r['title']),
        (t('What happened', 'Ce qui s’est passé'), (r) => _event(r, t)),
        (t('Recipient', 'Destinataire'), (r) => word('recipient', r.opt('recipientKind'))),
        (
          t('Results', 'Résultats'),
          (r) => [
            for (final c in r.list('channels'))
              '${methodName(c.opt('method') ?? c.s('channel'), t)}: ${word('confirmation', c.opt('confirmation'))}',
          ].join(' · '),
        ),
      ],
      panel: (context, bench, id, row) =>
          id == null ? null : _Delivery(bench, id, key: ValueKey(id)),
    );
  }

  static String? _event(Json row, Translate t) {
    final name = SchoolEvent.fromKey(row.opt('eventKey'))?.label(t);
    return name == row.opt('title') ? null : name;
  }
}

class _Delivery extends StatelessWidget {
  const _Delivery(this.bench, this.id, {super.key});
  final Bench bench;
  final String id;

  @override
  Widget build(BuildContext context) => Reads<Json>(
    load: () => context.work.client.getNotificationDeliveryInspection({'deliveryId': id}),
    waiting: Inspector(
      title: context.t('Sent notification', 'Notification envoyée'),
      onClose: bench.close,
      child: const LoadingState(),
    ),
    failed: (context, error, retry) => Inspector(
      title: context.t('Sent notification', 'Notification envoyée'),
      onClose: bench.close,
      child: ReadFailure(bench, error, retry),
    ),
    builder: _view,
  );

  Widget _view(BuildContext context, Json data) {
    final t = context.t;
    final lang = context.lang;
    final row = data.obj('delivery');
    String word(String key, String? value) => deliveryWord(key, value, t);
    final short = data['detail'] == 'summary_only';
    final kind = row.opt('recipientKind'), who = row.opt('recipientId');
    final channels = data.list('channels');
    final snapshot = data['snapshot'] as Json?;
    final texts = _texts(snapshot);
    final values = snapshot?.obj('whatsapp').obj('parameters') ?? const {};
    return Inspector(
      cards: true,
      title: row.s('title'),
      subtitle: Text(
        [?SentLogPage._event(row, t), lang.dateTime(row.opt('createdAt'))].join(' · '),
      ),
      onClose: bench.close,
      actions: [
        if (kind != null && who != null)
          OutlinedButton.icon(
            onPressed: () => context.nav.peek(kind, who),
            icon: const Icon(Icons.person_outline, size: 18),
            label: Text(t('See the recipient', 'Voir le destinataire')),
          ),
      ],
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (short)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Notice(
                  t(
                    'Old message: only the summary is kept.',
                    'Message ancien : seul le résumé est conservé.',
                  ),
                ),
              ),
            SectionCard(
              t('How it was sent', 'Comment elle a été envoyée'),
              children: [
                if (channels.isEmpty)
                  Text(
                    t(
                      'It stayed in the app. No other channel was used.',
                      'Elle est restée dans l’application. Aucun autre canal n’a été utilisé.',
                    ),
                  ),
                Ruled(gap: 2, [for (final channel in channels) _Channel(channel, short: short)]),
                if (data.on('contactsMasked') && channels.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.sm),
                    child: Text(
                      t(
                        'Contacts are partly hidden because you cannot open this person’s record.',
                        'Les coordonnées sont en partie masquées, car vous ne pouvez pas ouvrir la fiche de cette personne.',
                      ),
                      style: context.type.bodySmall,
                    ),
                  ),
              ],
            ),
            SectionCard(
              t('What was sent', 'Ce qui a été envoyé'),
              children: [
                if (texts.isEmpty)
                  Text(t('The text was not kept.', 'Le texte n’a pas été conservé.')),
                Ruled(gap: 2, [
                  for (final entry in texts.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.value
                                .map(
                                  (key) => switch (key) {
                                    'email.subject' => t('Email subject', 'Objet de l’e-mail'),
                                    'push.title' => t(
                                      'Notification title',
                                      'Titre de la notification',
                                    ),
                                    'email.body' => t('Email', 'E-mail'),
                                    'push.body' => t(
                                      'Phone notification',
                                      'Notification sur le téléphone',
                                    ),
                                    _ => 'SMS',
                                  },
                                )
                                .join(' · '),
                            style: context.type.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(entry.key),
                        ],
                      ),
                    ),
                ]),
                if (values.isNotEmpty)
                  Facts([for (final e in values.entries) ('WhatsApp ${e.key}', '${e.value}')]),
              ],
            ),
            SectionCard(
              t('For support', 'Pour l’assistance'),
              children: [
                Facts([
                  (t('Reference', 'Référence'), id),
                  (t('Source key', 'Clé source'), row.opt('sourceKey') ?? '—'),
                  if (row.opt('eventKey') case final key?) (t('Event', 'Événement'), key),
                  if (data['job'] case final Json job?)
                    (t('Sending job', 'Tâche d’envoi'), word('transport', job.opt('status'))),
                ]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Each different text once, with the places that used it.
  Map<String, List<String>> _texts(Json? snapshot) {
    final content = snapshot?.obj('content');
    final grouped = <String, List<String>>{};
    for (final (channel, key) in const [
      ('email', 'subject'),
      ('push', 'title'),
      ('email', 'body'),
      ('push', 'body'),
      ('sms', 'body'),
    ]) {
      final raw = content?.obj(channel).opt(key);
      final text = raw != null && channel == 'email' && key == 'body'
          ? sampleRuns(raw).map((run) => run.text).join().trim()
          : raw;
      if (text != null && text.isNotEmpty) (grouped[text] ??= []).add('$channel.$key');
    }
    return grouped;
  }
}

class _Channel extends StatelessWidget {
  const _Channel(this.channel, {required this.short});
  final Json channel;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    String word(String key, String? value) => deliveryWord(key, value, t);
    final attempts = channel.list('attempts');
    final why = channel.opt('skipReason') ?? channel.opt('failureCode');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TwoLine(
                  methodName(channel.opt('method') ?? channel.s('channel'), t),
                  channel.opt('destination') ?? t('Contact not recorded', 'Contact non enregistré'),
                ),
              ),
              StatusPill(
                word('confirmationShort', channel.opt('confirmation')),
                tone: _tone(channel.opt('confirmation')),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            why == null
                ? '${word('confirmation', channel.opt('confirmation'))}.'
                : '${word('failure', why)}.',
            style: context.type.bodySmall,
          ),
          if (attempts.isEmpty && !short && channel['confirmation'] != 'skipped')
            Text(t('Not tried yet.', 'Pas encore tenté.'), style: context.type.bodySmall),
          for (final attempt in attempts)
            Padding(
              padding: const EdgeInsets.only(top: Gap.sm, left: Gap.md),
              child: Text(
                [
                  '${lang.dateTime(attempt.opt('createdAt'))} · ${word('transport', attempt.opt('status'))}',
                  if (attempt.opt('failureCode') case final code?) word('failure', code),
                  for (final receipt in attempt.list('receipts'))
                    '${lang.dateTime(receipt.opt('occurredAt'))} · ${word('transport', receipt.opt('status'))}',
                  if (attempt.opt('providerMessageId') case final ref?)
                    t('Provider reference: $ref', 'Référence du fournisseur : $ref'),
                ].join('\n'),
                style: context.type.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
