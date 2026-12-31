import 'package:edaya_shared/mobile_design.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import 'inbox_controller.dart';
import 'inbox_routes.dart';

class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return const _LiveInboxPage();
    }
    return const _MockInboxPage();
  }
}

class _MockInboxPage extends LScopedView<StoreBoundController> {
  const _MockInboxPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;
    if (GoRouterState.of(context).uri.path.startsWith('/inbox/avis')) {
      return MobilePage(
        children: [
          MobileNote(
            icon: Icons.poll_outlined,
            text: context.tr.familyFeedbackEmpty,
          ),
        ],
      );
    }
    final messages = store.messages;
    return WorkspaceTabs(
      values: const ['conversations', 'notifications'],
      labels: [
        context.tr.messagingConversations,
        store.unreadCount == 0
            ? context.tr.workspaceNotifications
            : '${context.tr.workspaceNotifications} (${store.unreadCount})',
      ],
      children: [
        MobilePage(
          children: [
            MobileNote(
              icon: Icons.forum_outlined,
              text: context.tr.messagingEmpty,
            ),
          ],
        ),
        MobilePage(
          children: [
            if (messages.isEmpty)
              MobileNote(
                icon: Icons.notifications_none,
                text: context.tr.noMessages,
              )
            else
              MobileRows(
                children: [
                  for (final m in messages)
                    MobileMessageRow(
                      leading: const MobileContactAvatar(
                        icon: Icons.notifications_outlined,
                      ),
                      title: m.title,
                      preview: m.body,
                      previewLines: 2,
                      at: m.sentAt,
                      unread: !m.read,
                      onTap: () => context.push(inboxMessagePath(m.id)),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _LiveInboxPage extends LScopedView<InboxController> {
  const _LiveInboxPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<InboxController>(
      () => InboxController(
        session: scope.find<AppSessionController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
        studentContext: scope.find<StudentContextController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, InboxController controller) {
    if (!GoRouterState.of(context).uri.path.startsWith('/inbox/avis')) {
      return _MessageList(controller: controller);
    }
    return _CampaignList(controller: controller);
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.controller});

  final InboxController controller;

  @override
  Widget build(BuildContext context) {
    return LWatch(() {
      final student = context.levit
          .find<StudentContextController>()
          .activeStudent
          .value;
      return MessagingInbox(
        guardian: true,
        onRefreshNotices: controller.loadInbox,
        noticesBusy: controller.loadingNotices.value,
        onMoreNotices: controller.hasMore.value ? controller.loadMore : null,
        loadingMoreNotices: controller.loadingMore.value,
        noticesError: controller.errorMessage.value,
        studentId: student?.id,
        studentName: student?.fullName,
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
          if (context.mounted && !controller.isClosed) {
            await controller.refreshNotice(id);
          }
        },
      );
    });
  }
}

class _CampaignList extends StatelessWidget {
  const _CampaignList({required this.controller});

  final InboxController controller;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final read = controller.campaigns.value;
    final campaigns = read.lastValue ?? const [];
    final failure = read.failure(context.tr.couldNotLoadInbox);
    final loading = read.isWaiting;
    return MobilePage(
      onRefresh: controller.refreshRelated,
      children: [
        if (loading && campaigns.isEmpty) const LinearProgressIndicator(),
        if (failure.isNotEmpty)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: failure,
            action: context.tr.retry,
            onAction: controller.refreshRelated,
          )
        else if (campaigns.isEmpty && !loading)
          MobileNote(
            icon: Icons.poll_outlined,
            text: context.tr.familyFeedbackEmpty,
          ),
        if (campaigns.isNotEmpty) ...[
          MobileSectionTitle(
            title: controller.openCampaignCount == 0
                ? words(context, 'Tout est complété', 'All completed')
                : context.tr.openSurveyCount(controller.openCampaignCount),
          ),
          MobileRows(
            children: [
              for (final item in campaigns)
                MobileRow(
                  icon: item.hasOpenTargets
                      ? Icons.rate_review_outlined
                      : Icons.check_circle_outline,
                  iconColor: item.hasOpenTargets
                      ? Theme.of(context).colorScheme.primary
                      : MobileColors.of(context).ok,
                  title: item.title,
                  subtitle: words(
                    context,
                    '${item.completed} sur ${item.total} complétés',
                    '${item.completed} of ${item.total} completed',
                  ),
                  below: item.total == 0
                      ? null
                      : MobileBar(value: item.completed / item.total),
                  onTap: () async {
                    await context.push(
                      '/inbox/avis/${Uri.encodeComponent(item.campaignId)}',
                    );
                    if (!controller.isClosed) await controller.refreshRelated();
                  },
                ),
            ],
          ),
        ],
      ],
    );
  });
}
