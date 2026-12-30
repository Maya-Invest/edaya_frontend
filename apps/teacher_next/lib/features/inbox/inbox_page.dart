import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../design/components/sheet_body.dart';
import 'inbox_delivery.dart';
import 'inbox_routes.dart';
import 'live_inbox_controller.dart';
import 'message_detail_controller.dart';

/// Conversations with every family, whatever their class, and notices.
class InboxPage extends LView<LiveInboxController> {
  const InboxPage({super.key});

  @override
  Widget buildView(BuildContext context, LiveInboxController controller) =>
      TeacherPage(
        title: context.tr.navInbox,
        child: MessagingInbox(
          onCompose: () => context.push('/inbox/new'),
          onRefreshNotices: controller.loadInbox,
          noticesBusy: controller.loadingNotices.value,
          onMoreNotices: controller.hasMore.value ? controller.loadMore : null,
          loadingMoreNotices: controller.loadingMore.value,
          noticesError: controller.errorMessage.value,
          notices: [
            for (final m in controller.deliveries.value.where(
              (m) => m.eventKey != 'conversation.message',
            ))
              MessagingNotice(
                id: m.id,
                title: m.title,
                body: m.body,
                unread: m.isUnread,
                at: m.sortDate,
              ),
          ],
          onNotice: (id) async {
            await context.push(inboxMessagePath(id));
            if (!controller.isClosed) await controller.refreshNotice(id);
          },
        ),
      );
}

/// One notice in full; opening it marks it read.
class MessageDetailPage extends LScopedView<MessageDetailController> {
  const MessageDetailPage({super.key, required this.messageId});

  final String messageId;

  @override
  void onConfigureScope(LevitScope scope) {
    InboxDelivery? initial;
    try {
      initial = scope.find<LiveInboxController>().deliveryById(messageId);
    } on Object {
      initial = null;
    }
    scope.put<MessageDetailController>(
      () => MessageDetailController(
        messageId: messageId,
        initialDelivery: initial,
        schoolClient: scope.find<SchoolClientFactory>(),
        onDeliveryUpdated: (updated) {
          try {
            scope.find<LiveInboxController>().applyDeliveryUpdate(updated);
          } on Object {
            // Inbox list may not be mounted.
          }
        },
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, MessageDetailController controller) {
    final message = controller.delivery.value;
    if (message == null) {
      return SheetBody(
        children: [
          if (controller.loading.value)
            const Center(child: CircularProgressIndicator())
          else
            MobileNote(
              icon: Icons.mark_email_unread_outlined,
              text: controller.errorMessage.value.isEmpty
                  ? context.tr.messageNotFound
                  : controller.errorMessage.value,
            ),
        ],
      );
    }
    final text = Theme.of(context).textTheme;
    return SheetBody(
      children: [
        if (controller.isMarkingRead.value) const LinearProgressIndicator(),
        MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Text(message.title, style: text.titleLarge),
              if (message.sortDate case final sent?)
                Text(
                  dayText(context, sent.toLocal()),
                  style: text.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              Text(message.body, style: text.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}
