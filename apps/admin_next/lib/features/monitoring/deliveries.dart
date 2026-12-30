import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/nav.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';

const _channels = ['email', 'sms', 'whatsapp', 'push'];
const _outcomes = [
  'failed', 'uncertain', 'accepted_only', 'confirmed_delivered', 'read', 'pending', 'skipped', //
];
const _recipients = ['guardian', 'student', 'teacher', 'staff'];

class DeliveriesController extends ListingController<Delivery> {
  DeliveriesController(super.session, super.nav) : super(path: '/deliveries');

  @override
  String idOf(Delivery item) => item.id;

  @override
  Future<ListPage<Delivery>> load(Map<String, String> query, int offset) async {
    String? text(String key) {
      final value = query[key]?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final to = utcBound(query['to'], end: true);
    final until = DateTime.tryParse(query['until'] ?? '')?.toUtc();
    final result = await session.api.listNotificationDeliveries({
      'offset': offset,
      'limit': pageSize,
      'schoolId': ?text('schoolId'),
      'channel': ?oneOf(query['channel'], _channels),
      'outcome': ?oneOf(query['outcome'], _outcomes),
      'recipientKind': ?oneOf(query['recipientKind'], _recipients),
      'recipientId': ?text('recipientId'),
      'eventKey': ?text('eventKey'),
      'from': ?utcBound(query['from']),
      // The overview links with the exact end of its count so numbers agree.
      if (to != null)
        'to': until != null && until.toIso8601String().substring(0, 10) == to.substring(0, 10)
            ? until.toIso8601String()
            : to,
    });
    final Json raw = result;
    final items = [for (final row in (raw['items'] as List).cast<Json>()) Delivery(row)];
    final next = (raw['nextOffset'] as num?)?.toInt();
    return ListPage(items, offset: offset, more: next != null, next: next);
  }

  late final _inspected = lxComputed(() => selectedId);

  /// Inspections are audited, so one runs only when a delivery is opened.
  late final inspection = lxAsyncComputed<Json?>(() async {
    final id = _inspected();
    if (id == null) return null;
    return await session.api.inspectNotificationDelivery({'deliveryId': id}) as Json;
  }, isSensitive: true);
}

class DeliveriesPage extends StatelessWidget {
  const DeliveriesPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<DeliveriesController>.put(
    () => DeliveriesController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) => ListingBench<Delivery>(
      controller: c,
      panelWidth: 500,
      title: context.t('Notification deliveries', 'Envois de notifications'),
      description: context.t(
        'Contacts stay masked. Opening a delivery is recorded.',
        'Les coordonnées restent masquées. L’ouverture d’un envoi est consignée.',
      ),
      filters: (context) => [
        ChoiceFilter<String>(
          label: context.t('Outcome', 'Résultat'),
          value: oneOf(c.filterOrNull('outcome'), _outcomes),
          options: {for (final code in _outcomes) code: context.word(code)},
          onChanged: (value) => c.setFilter({'outcome': value}),
        ),
        SchoolFilter(
          value: c.filterOrNull('schoolId'),
          onChanged: (value) => c.setFilter({'schoolId': value}),
        ),
        ChoiceFilter<String>(
          label: context.t('Channel', 'Canal'),
          value: oneOf(c.filterOrNull('channel'), _channels),
          options: {for (final code in _channels) code: context.word(code)},
          onChanged: (value) => c.setFilter({'channel': value}),
        ),
        PeriodFilter(
          from: c.filterOrNull('from'),
          to: c.filterOrNull('to'),
          onChanged: (from, to) => c.setFilter({'from': from, 'to': to, 'until': null}),
        ),
        ChoiceFilter<String>(
          label: context.t('Event', 'Événement'),
          value: c.filterOrNull('eventKey'),
          options: {
            for (final code in eventLabels.keys) code: context.event(code),
            if (c.filterOrNull('eventKey') case final custom? when !eventLabels.containsKey(custom))
              custom: custom,
          },
          onChanged: (value) => c.setFilter({'eventKey': value}),
        ),
        ChoiceFilter<String>(
          label: context.t('Sent to', 'Destinataire'),
          value: oneOf(c.filterOrNull('recipientKind'), _recipients),
          options: {for (final code in _recipients) code: context.word(code)},
          onChanged: (value) => c.setFilter({'recipientKind': value}),
        ),
        TextFilter(
          label: context.t('Recipient ID', 'Identifiant du destinataire'),
          value: c.filterOrNull('recipientId'),
          onChanged: (value) => c.setFilter({'recipientId': value}),
        ),
      ],
      emptyTitle: context.t('No deliveries recorded', 'Aucun envoi enregistré'),
      emptyIcon: Icons.send_outlined,
      leading: (_, row) => SchoolCrest(row.schoolId),
      labelOf: (row) => '${row.title}, ${context.word(row.status)}',
      columns: [
        Col(
          label: context.t('Notification', 'Notification'),
          flex: 5,
          cell: (context, row) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                row.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.titleSmall,
              ),
              SchoolName(row.schoolId, style: context.type.bodySmall),
            ],
          ),
        ),
        Col(
          label: context.t('Channels', 'Canaux'),
          flex: 3,
          from: 440,
          cell: (context, row) => row.channels.isEmpty
              ? const Cell('—')
              : Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [for (final channel in row.channels.take(3)) _ChannelMark(channel)],
                ),
        ),
        Col(
          label: context.t('Sent', 'Envoi'),
          width: 116,
          from: 640,
          cell: (context, row) => Cell(context.lang.ago(row.createdAt)),
        ),
        Col(
          label: context.t('Status', 'État'),
          width: 118,
          from: 740,
          cell: (context, row) => context.status(row.status),
        ),
      ],
      panel: (context, row, _) => row == null ? null : _DeliveryPanel(c, row.id, row),
      detached: (context, id) => _DeliveryPanel(c, id, null),
    ),
  );
}

/// Channel and outcome in one mark. The tooltip and label carry the words.
class _ChannelMark extends StatelessWidget {
  const _ChannelMark(this.channel);
  final Json channel;

  @override
  Widget build(BuildContext context) {
    final kind = channel['channel'] as String;
    final outcome = channel['confirmation'] as String;
    final tone = context.tone(outcome);
    final words = '${context.word(kind)}: ${context.word(outcome)}';
    return Tooltip(
      message: words,
      child: Semantics(
        label: words,
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: tone.soft(context.ed),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(channelIcon(kind), size: 15, color: tone.ink(context.ed)),
              const SizedBox(width: 4),
              Icon(tone.icon, size: 13, color: tone.ink(context.ed)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeliveryPanel extends StatelessWidget {
  const _DeliveryPanel(this.c, this.id, this.row);
  final DeliveriesController c;
  final String id;
  final Delivery? row;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final status = c.inspection();
    final detail = status.isWaiting ? null : status.lastValue;
    final delivery = detail == null ? row : Delivery(detail['delivery'] as Json);
    final Json? snapshot = detail?['snapshot'] as Json?;
    final Json? content = snapshot?['content'] as Json?;
    final channels = (detail?['channels'] as List? ?? const []).cast<Json>();
    final Json? parameters = snapshot?['whatsapp']?['parameters'] as Json?;
    final sent = <(String, String?, String?)>[
      for (final (kind, title, body) in [
        ('push', content?['push']?['title'], content?['push']?['body']),
        ('email', content?['email']?['subject'], content?['email']?['body']),
        ('sms', null, content?['sms']?['body']),
        ('whatsapp', null, parameters?.values.whereType<String>().join('\n')),
      ])
        if (channels.any((channel) => channel['channel'] == kind) &&
            [title, body].any((part) => part is String && part.isNotEmpty))
          (kind, title as String?, body as String?),
    ];
    return Inspector(
      key: ValueKey(id),
      title: delivery?.title ?? context.t('Delivery', 'Envoi'),
      subtitle: delivery == null ? null : SchoolLink(delivery.schoolId),
      status: [if (delivery != null) context.status(delivery.status)],
      onClose: c.close,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status case LxError(:final error))
            FailedState(message: describeError(error, context.t), retry: c.inspection.refresh)
          else if (detail == null)
            const LoadingState()
          else ...[
            if (detail['detail'] == 'summary_only')
              Notice(
                context.t(
                  'Only a summary is kept for this delivery. Channel history is missing.',
                  'Seul un résumé est conservé pour cet envoi. L’historique par canal est absent.',
                ),
                tone: Tone.neutral,
              ),
            for (final channel in channels) _ChannelHistory(channel),
            if (sent.isNotEmpty) ...[
              SectionTitle(context.t('What was sent', 'Contenu envoyé')),
              for (final (kind, title, body) in sent)
                _Content(kind: kind, title: title, body: body),
            ],
            SectionTitle(context.t('Details', 'Détails')),
            Facts([
              if (delivery!.eventKey != null)
                (context.t('Event', 'Événement'), context.event(delivery.eventKey!)),
              if (delivery.recipientKind != null)
                (context.t('Sent to', 'Destinataire'), context.word(delivery.recipientKind)),
              if (delivery.recipientId != null)
                (
                  context.t('Recipient ID', 'Identifiant du destinataire'),
                  CopyableId(delivery.recipientId!),
                ),
              (context.t('Created', 'Création'), context.lang.dateTime(delivery.createdAt)),
              if (delivery.failure != null) (context.t('Failure', 'Échec'), delivery.failure),
              if (detail['job'] case final Json job)
                (context.t('Job', 'Tâche'), context.word(job['status'] as String)),
              (context.t('Delivery ID', 'Identifiant'), CopyableId(delivery.id)),
            ]),
          ],
        ],
      ),
    );
  });
}

class _Content extends StatelessWidget {
  const _Content({required this.kind, this.title, this.body});
  final String kind;
  final String? title, body;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: Gap.sm),
    padding: const EdgeInsets.all(Gap.md),
    decoration: BoxDecoration(
      color: context.ed.wash,
      borderRadius: BorderRadius.circular(Corner.control),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          channelIcon(kind),
          size: 18,
          color: context.ed.muted,
          semanticLabel: context.word(kind),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((title ?? '').isNotEmpty) Text(title!, style: context.type.labelMedium),
              if ((body ?? '').isNotEmpty) SelectableText(body!, style: context.type.bodyMedium),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One channel as a timeline of tries, each with the provider's receipts.
class _ChannelHistory extends StatelessWidget {
  const _ChannelHistory(this.channel);
  final Json channel;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final attempts = (channel['attempts'] as List? ?? const []).cast<Json>();
    final failure = channel['failureCode'] as String? ?? channel['skipReason'] as String?;
    Widget step(String label, String at, Tone tone, {bool last = false, String? note}) =>
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 18,
                child: Column(
                  children: [
                    const SizedBox(height: 5),
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: tone.ink(c), shape: BoxShape.circle),
                    ),
                    if (!last) Expanded(child: Container(width: 1.5, color: c.line)),
                  ],
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: context.type.labelMedium),
                      Text(
                        [context.lang.dateTime(at), ?note].join(' · '),
                        style: context.type.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
    final steps = <(String, String, Tone, String?)>[
      for (final attempt in attempts) ...[
        (
          attempt['uncertain'] == true
              ? '${context.word(attempt['status'] as String)} · ${context.word('uncertain')}'
              : context.word(attempt['status'] as String),
          attempt['createdAt'] as String,
          attempt['uncertain'] == true ? Tone.warn : context.tone(attempt['status'] as String),
          attempt['failureCode'] as String?,
        ),
        for (final receipt in (attempt['receipts'] as List? ?? const []).cast<Json>())
          (
            context.word(receipt['status'] as String),
            receipt['occurredAt'] as String,
            context.tone(receipt['status'] as String),
            context.t('provider receipt', 'accusé du prestataire'),
          ),
      ],
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: Gap.md),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.sm,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(channelIcon(channel['channel'] as String), size: 19, color: c.muted),
                  const SizedBox(width: Gap.sm),
                  Text(context.word(channel['channel'] as String), style: context.type.titleSmall),
                ],
              ),
              context.status(channel['confirmation'] as String),
            ],
          ),
          if (channel['destination'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(channel['destination'] as String, style: context.type.bodySmall),
            ),
          if (failure != null)
            Padding(padding: const EdgeInsets.only(top: 4), child: CopyableId(failure)),
          const SizedBox(height: 10),
          for (final (i, s) in steps.indexed)
            step(s.$1, s.$2, s.$3, note: s.$4, last: i == steps.length - 1),
        ],
      ),
    );
  }
}
