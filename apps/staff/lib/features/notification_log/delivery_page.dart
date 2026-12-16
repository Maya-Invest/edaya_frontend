import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'log_labels.dart';
import 'notification_log_controller.dart';

DeskTone deliveryTone(String? value) => switch (value) {
  'read' || 'confirmed_delivered' => DeskTone.success,
  'accepted_only' => DeskTone.info,
  'failed' => DeskTone.danger,
  'uncertain' => DeskTone.warning,
  _ => DeskTone.neutral,
};

class DeliveryPageView extends LScopedView<DeliveryController> {
  const DeliveryPageView(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => DeliveryController(scope.find<NotificationLogController>(), id),
    );
  }

  @override
  Widget buildView(BuildContext context, DeliveryController controller) {
    final c = controller;
    final t = context.t;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.back},
      child: Focus(
        autofocus: true,
        child: StaffScrollPage(
          child: DeskPage(
            reading: true,
            title:
                c.data?['delivery']?['title'] ??
                t('Envoi de notification', 'Notification delivery'),
            primary: TextButton.icon(
              onPressed: c.back,
              label: Text(t('Historique', 'All deliveries')),
              icon: const Icon(Icons.arrow_back, size: Desk.icon),
            ),
            body: result(context, c, (data) {
              final l = context.labels;
              final Json delivery = data['delivery'];
              final channels = rows(data['channels']);
              final summary = data['detail'] == 'summary_only';
              final event = l.eventLabel(delivery);
              return SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.inset,
                  children: [
                    Text(
                      [
                        if (event != delivery['title']) event,
                        l.logLabel('recipient', delivery['recipientKind']),
                        l.logTime(delivery['createdAt'], precise: true),
                      ].join(' · '),
                      style: context.type.bodyMedium?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                    if (summary)
                      Text(
                        t(
                          'Résumé uniquement. Les détails des tentatives ont expiré.',
                          'Summary only. Attempt details have expired.',
                        ),
                      ),
                    if (data['contactsMasked'] == true && channels.isNotEmpty)
                      Text(
                        t(
                          'Les coordonnées sont masquées.',
                          'Contact details are masked.',
                        ),
                      ),
                    DeskCollectionToolbar(
                      heading: t('Canaux', 'Channels'),
                      summary: context.labels.resultCount(channels.length),
                    ),
                    if (channels.isEmpty)
                      Text(t('Aucun canal enregistré', 'No channel recorded')),
                    for (final (index, channel) in channels.indexed)
                      _Channel(channel, summary, index),
                    const Divider(height: 1),
                    if (data['snapshot'] != null)
                      const _Content()
                    else if (!summary)
                      Text(
                        t(
                          'Le contenu de cet envoi n’a pas été enregistré.',
                          'The sent content was not recorded.',
                        ),
                      ),
                    DeskDisclosure(
                      title: t('Détails techniques', 'Technical details'),
                      summary: '',
                      children: [
                        _fact(
                          context,
                          t('Identifiant de l’envoi', 'Delivery ID'),
                          id,
                        ),
                        _fact(
                          context,
                          t('Clé source', 'Source key'),
                          delivery['sourceKey'] ?? l.logLabel('source'),
                        ),
                        if (delivery['eventKey'] case final String key)
                          _fact(
                            context,
                            t('Clé de l’événement', 'Event key'),
                            key,
                          ),
                        if (data['job'] != null)
                          _fact(
                            context,
                            t('Tâche d’envoi', 'Sending job'),
                            l.logLabel('transport', data['job']['status']),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

Widget _fact(BuildContext context, String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: Desk.micro),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Desk.micro,
    children: [
      Text(
        label,
        style: context.type.bodySmall?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
      Text(value),
    ],
  ),
);

class _Content extends LView<DeliveryController> {
  const _Content();
  @override
  Widget buildView(BuildContext context, DeliveryController controller) {
    final t = context.t;
    final Json snapshot = controller.data!['snapshot'];
    final params = (snapshot['whatsapp']?['parameters'] as Json?) ?? {};
    final language = switch (snapshot['language']) {
      'en' => 'English',
      'fr' => 'Français',
      _ => snapshot['language'] ?? context.labels.logLabel('language'),
    };
    String label(String field) => switch (field) {
      'email.subject' => t('Objet de l’e-mail', 'Email subject'),
      'push.title' => t('Titre push', 'Push title'),
      'email.body' => t('E-mail', 'Email'),
      'push.body' => 'Push',
      _ => 'SMS',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        DeskGroup([
          Text(
            t('Contenu envoyé', 'Sent content'),
            style: context.type.titleLarge,
          ),
          Text(language, style: context.type.bodySmall),
        ]),
        for (final entry in controller.content.entries)
          _fact(
            context,
            entry.value.map(label).join(' · '),
            entry.key == controller.data!['delivery']['title']
                ? t(
                    'Identique au titre de l’envoi',
                    'Same as the delivery title',
                  )
                : entry.key,
          ),
        if (params.isNotEmpty)
          DeskDisclosure(
            title: t('Valeurs WhatsApp', 'WhatsApp values'),
            summary: '(${params.length})',
            children: [
              for (final pair in params.entries)
                _fact(context, pair.key, pair.value),
            ],
          ),
      ],
    );
  }
}

class _Channel extends LView<DeliveryController> {
  const _Channel(this.channel, this.summary, this.index);
  final int index;
  final Json channel;
  final bool summary;
  @override
  Widget buildView(BuildContext context, DeliveryController controller) {
    final t = context.t;
    final l = context.labels;
    final attempts = rows(channel['attempts'] ?? []);
    Widget reason(String value) {
      final label = l.logLabel('failure', value);
      return _fact(
        context,
        t('Échec', 'Failure'),
        label == value ? value : '$label · $value',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        DeskGroup([
          Text(
            l.logLabel('channel', channel['channel']),
            style: context.type.titleMedium,
          ),
          DeskStatus(
            l.logLabel('confirmation', channel['confirmation']),
            tone: deliveryTone(channel['confirmation']),
          ),
        ]),
        _fact(
          context,
          t('Destination', 'Sent to'),
          channel['destination'] ?? l.logLabel('destination'),
        ),
        if (channel['channel'] != channel['method'])
          _fact(
            context,
            t('Méthode', 'Method'),
            l.logLabel('channel', channel['method']),
          ),
        if (channel['skipReason'] case final String why)
          _fact(
            context,
            t('Motif du non-envoi', 'Why it was not sent'),
            l.logLabel('failure', why),
          ),
        if (channel['failureCode'] case final String code) reason(code),
        if (attempts.isEmpty && !summary)
          Text(t('Aucune tentative enregistrée.', 'No attempt recorded yet.')),
        if (attempts.isNotEmpty) ...[
          DeskCollectionToolbar(
            heading: t('Tentatives', 'Attempts'),
            summary: context.labels.resultCount(attempts.length),
            expanded: controller.attemptsOpen(index),
            onToggle: () => controller.toggleAttempts(index),
          ),
          if (controller.attemptsOpen(index))
            for (final attempt in attempts) ...[
              Text(
                '${l.logTime(attempt["createdAt"], precise: true)} · ${l.logLabel("transport", attempt["status"])}',
                style: context.type.titleSmall,
              ),
              _fact(
                context,
                t('Méthode', 'Method'),
                l.logLabel('channel', attempt['method']),
              ),
              _fact(
                context,
                t('Identifiant du fournisseur', 'Provider message ID'),
                attempt['providerMessageId'] ?? l.logLabel('provider'),
              ),
              if (attempt['failureCode'] case final String failure)
                reason(failure),
              _fact(
                context,
                t('Accusés du fournisseur', 'Provider receipts'),
                _receipts(l, rows(attempt['receipts'] ?? [])),
              ),
            ],
        ],
      ],
    );
  }

  String _receipts(StaffLabels l, List<Json> items) => items.isEmpty
      ? l.t('Aucun accusé reçu', 'No receipt received')
      : items
            .map(
              (item) =>
                  '${l.logLabel("transport", item["status"])} · ${l.logTime(item["occurredAt"], precise: true)}',
            )
            .join('\n');
}
