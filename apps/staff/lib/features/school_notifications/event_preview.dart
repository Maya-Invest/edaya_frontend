import 'package:edaya_staff/common/models/message_text.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'event_preview_controller.dart';
import 'school_event.dart';
import 'school_notifications_controller.dart';

class EventPreview extends LScopedView<EventPreviewController> {
  const EventPreview(this.event, {super.key});
  final SchoolEvent event;
  @override
  List<Object?> get args => [event];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => EventPreviewController(
        scope.find<SchoolNotificationsController>(),
        event,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, EventPreviewController controller) {
    final c = controller;
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: Desk.related,
          spacing: Desk.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              t('Aperçu du message', 'Message preview'),
              style: context.type.titleLarge,
            ),
            DeskGroup([
              for (final locale in ['fr', 'en'])
                ChoiceChip(
                  label: Text(locale.toUpperCase()),
                  showCheckmark: false,
                  selected: c.locale == locale,
                  onSelected: (_) => c.chooseLocale(locale),
                ),
            ]),
          ],
        ),
        Text(
          t(
            'Exemple avec des données fictives. Aucun envoi.',
            'Sample data only. No message will be sent.',
          ),
          style: context.type.bodySmall,
        ),
        DeskGroup([
          for (final ch in event.previews)
            ChoiceChip(
              label: Text(methodName(ch, context.labels)),
              showCheckmark: false,
              selected: c.channel == ch,
              onSelected: (_) => c.chooseChannel(ch),
            ),
        ]),
        Semantics(
          liveRegion: true,
          child: Container(
            constraints: const BoxConstraints(minHeight: Desk.actions),
            padding: const EdgeInsets.all(Desk.inset),
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(Desk.panelRadius),
            ),
            child: switch (c.status) {
              LxSuccess<Json>(:final value) => _sample(context, value),
              LxError() => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(
                      'Aperçu indisponible pour ce canal.',
                      'Preview unavailable for this channel.',
                    ),
                  ),
                  TextButton(
                    onPressed: c.load,
                    child: Text(t('Réessayer', 'Retry')),
                  ),
                ],
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ),
      ],
    );
  }

  Widget _sample(BuildContext context, Json sample) {
    final Json? content = sample['content'];
    final t = context.t;
    if (sample['available'] != true || content == null) {
      return Text(
        [
          t('Aperçu indisponible', 'Preview unavailable'),
          if (sample['reason'] != null)
            templateLabel(
              'availabilityReason.${sample['reason']}',
              context.labels,
            ),
        ].join(' · '),
      );
    }
    final List<SampleRun>? runs = sample['runs'];
    final sms = content['sms'];
    final wa = content['whatsapp'];
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Desk.related,
        children: [
          for (final title in {
            content['subject'],
            content['title'],
          }.whereType<String>())
            Text(title, style: context.type.titleLarge),
          if (runs != null && runs.isNotEmpty)
            Text.rich(
              TextSpan(
                children: [
                  for (final run in runs)
                    TextSpan(
                      text: run.text,
                      style: TextStyle(
                        fontWeight: run.bold ? FontWeight.w600 : null,
                        decoration: run.link ? TextDecoration.underline : null,
                      ),
                    ),
                ],
              ),
            )
          else if (content['text'] != null)
            Text(content['text']),
          for (final button in rows(content['buttons'] ?? const []))
            Text(
              button['label'] ?? button['url'] ?? '',
              style: context.type.labelLarge,
            ),
          if (sms != null)
            Text(
              "${sms['segments']} segment(s) · ${sms['encoding'] == 'gsm7' ? 'GSM-7' : 'Unicode'}",
              style: context.type.bodySmall,
            ),
          if (wa != null) ...[
            Text(
              "${wa['templateName']} · ${wa['language']} · ${templateLabel('whatsappStatus.${wa['status']}', context.labels)}",
            ),
            Text((wa['parameters'] as List).join(' · ')),
          ],
        ],
      ),
    );
  }
}
