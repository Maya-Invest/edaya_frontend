import 'package:edaya_shared/src/ui/scoped_editor.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../access/school_client.dart';
import '../../l10n/l10n_extension.dart';
import '../../mobile/mobile_components.dart';
import '../../mobile/mobile_frame.dart';
import '../../mobile/mobile_theme.dart';
import '../../ui/workspace_tabs.dart';
import '../../ui/feature_actions.dart';
import '../auth/app_session_controller.dart';
import 'conversation_controller.dart';
import 'conversation_message_bubble.dart';
import 'mobile_conversation_list.dart';

String _enquiryStatus(BuildContext context, Object? status) => switch (status) {
  'awaiting_school' => context.tr.messagingAwaitingSchool,
  'awaiting_guardian' => context.tr.messagingAwaitingGuardian,
  'resolved' => context.tr.messagingResolved,
  _ => '',
};

class MessagingNotice {
  const MessagingNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.unread,
    this.at,
  });
  final String id, title, body;
  final bool unread;
  final DateTime? at;
}

class MessagingInbox extends LScopedView<ConversationController> {
  const MessagingInbox({
    super.key,
    required this.notices,
    required this.onNotice,
    this.onRefreshNotices,
    this.onMoreNotices,
    this.loadingMoreNotices = false,
    this.noticesBusy = false,
    this.noticesError = '',
    this.guardian = false,
    this.onCompose,
    this.studentId,
    this.studentName,
  });
  final List<MessagingNotice> notices;
  final bool noticesBusy, loadingMoreNotices;
  final Future<void> Function()? onMoreNotices;
  final String noticesError;
  final void Function(String id) onNotice;
  final Future<void> Function()? onRefreshNotices;
  final bool guardian;

  /// Starts a conversation on the mobile inbox, in place of the guardian form.
  final VoidCallback? onCompose;
  final String? studentId, studentName;
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ConversationController>(
    () => ConversationController(
      session: scope.find<AppSessionController>(),
      client: scope.find<SchoolClientFactory>(),
      visible: false,
    ),
  );
  @override
  Widget buildView(BuildContext context, ConversationController controller) {
    final combined =
        <({DateTime at, Map<String, dynamic>? row, MessagingNotice? notice})>[
          for (final row in controller.rows.value)
            (
              at: DateTime.parse(row['updatedAt'] as String),
              row: row,
              notice: null,
            ),
        ]..sort((a, b) => b.at.compareTo(a.at));
    final unread = controller.unreadCount.value;
    Future<void> compose() async {
      final id = await showLevitModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _ComposeMessage(
          key: ValueKey('${controller.identity.value}|$studentId'),
          controller: controller,
          studentId: studentId,
          studentName: studentName,
        ),
      );
      if (id != null && context.mounted) {
        context.push('/inbox/conversation/$id');
      }
    }

    if (MobileColors.maybeOf(context) != null) {
      return _mobile(context, controller, [
        for (final item in combined) item.row!,
      ], onCompose ?? (guardian ? compose : null));
    }
    return ConversationActivity(
      controller: controller,
      child: WorkspaceTabs(
        values: const ['conversations', 'notifications'],
        labels: [
          context.tr.messagingConversations,
          context.tr.workspaceNotifications,
        ],
        children: [
          FeatureActionPanel(
            actions: [
              if (guardian)
                FeatureAction(
                  context.tr.newConversation,
                  Icons.edit_outlined,
                  compose,
                ),
            ],
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(context.tr.unreadCount(unread)),
                      if (guardian && !phoneActions(context))
                        FilledButton.icon(
                          onPressed: compose,
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(context.tr.newConversation),
                        ),
                    ],
                  ),
                ),
                if (controller.busy.value) const LinearProgressIndicator(),
                if (controller.error.value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(context.tr.messagingUnavailable),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: controller.refresh,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (combined.isEmpty) const _NoMessages(),
                        for (final item in combined)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                item.row != null
                                    ? Icons.forum_outlined
                                    : Icons.notifications_outlined,
                              ),
                              title: Text(
                                item.row?['subject'] as String? ??
                                    item.notice!.title,
                                style: TextStyle(
                                  fontWeight:
                                      (item.row?['unread'] == true ||
                                          item.notice?.unread == true)
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              subtitle: Text(
                                item.row == null
                                    ? item.notice!.body
                                    : '${item.row!['destination'] == 'school' ? item.row!['schoolName'] : item.row!['teacherName']} · ${item.row!['studentName'] ?? item.row!['guardianName']}\n${item.row!['lastMessage']}${item.row!['destination'] == 'school' ? '\n${_enquiryStatus(context, item.row!['status'])}' : ''}',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing:
                                  (item.row?['unread'] == true ||
                                      item.notice?.unread == true)
                                  ? Icon(
                                      Icons.mark_email_unread_outlined,
                                      semanticLabel: context.tr.messagingUnread,
                                    )
                                  : null,
                              onTap: () {
                                if (item.row != null) {
                                  context.push(
                                    '/inbox/conversation/${item.row!['id']}',
                                  );
                                } else {
                                  onNotice(item.notice!.id);
                                }
                              },
                            ),
                          ),
                        if (controller.hasMoreRows.value)
                          TextButton(
                            onPressed: () => controller.refresh(more: true),
                            child: Text(context.tr.messagingLoadMore),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          RefreshIndicator(
            onRefresh: onRefreshNotices ?? controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (noticesBusy) const LinearProgressIndicator(),
                if (noticesError.isNotEmpty)
                  Text(context.tr.messagingUnavailable),
                if (!noticesBusy && noticesError.isEmpty && notices.isEmpty)
                  const _NoMessages(),
                for (final notice in notices)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        notice.unread
                            ? Icons.mark_email_unread_outlined
                            : Icons.notifications_outlined,
                      ),
                      title: Text(
                        notice.title,
                        style: TextStyle(
                          fontWeight: notice.unread ? FontWeight.bold : null,
                        ),
                      ),
                      subtitle: Text(
                        notice.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => onNotice(notice.id),
                    ),
                  ),
                if (onMoreNotices != null)
                  TextButton(
                    onPressed: loadingMoreNotices ? null : onMoreNotices,
                    child: Text(context.tr.messagingLoadMore),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobile(
    BuildContext context,
    ConversationController controller,
    List<Map<String, dynamic>> rows,
    VoidCallback? compose,
  ) {
    final unread = controller.unreadCount.value;
    final unreadNotices = notices.where((notice) => notice.unread).length;
    String counted(String label, int count) =>
        count == 0 ? label : '$label ($count)';
    return ConversationActivity(
      controller: controller,
      child: WorkspaceTabs(
        values: const ['conversations', 'notifications'],
        labels: [
          counted(context.tr.messagingConversations, unread),
          counted(context.tr.workspaceNotifications, unreadNotices),
        ],
        children: [
          Stack(
            fit: StackFit.expand,
            children: [
              MobilePage(
                storageKey: const PageStorageKey('conversations'),
                onRefresh: controller.refresh,
                bottomRoom: compose != null ? 96 : 24,
                children: [
                  if (controller.busy.value) const LinearProgressIndicator(),
                  if (controller.error.value.isNotEmpty)
                    MobileNote(
                      icon: Icons.cloud_off_outlined,
                      text: context.tr.messagingUnavailable,
                      action: context.tr.retry,
                      onAction: controller.refresh,
                    )
                  else if (rows.isEmpty && !controller.busy.value)
                    const _NoMessages(),
                  if (rows.isNotEmpty)
                    MobileRows(
                      children: [
                        for (final row in rows) _conversation(context, row),
                      ],
                    ),
                  if (controller.hasMoreRows.value)
                    TextButton(
                      onPressed: () => controller.refresh(more: true),
                      child: Text(context.tr.messagingLoadMore),
                    ),
                ],
              ),
              if (compose != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 16 + MediaQuery.paddingOf(context).bottom,
                  child: MobileWidth(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: FloatingActionButton.extended(
                            heroTag: null,
                            onPressed: compose,
                            icon: const Icon(Icons.edit_outlined),
                            label: Text(context.tr.newConversation),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          MobilePage(
            storageKey: const PageStorageKey('notices'),
            onRefresh: onRefreshNotices ?? controller.refresh,
            children: [
              if (noticesBusy) const LinearProgressIndicator(),
              if (noticesError.isNotEmpty)
                MobileNote(
                  icon: Icons.cloud_off_outlined,
                  text: noticesError,
                  action: context.tr.retry,
                  onAction: onRefreshNotices ?? controller.refresh,
                )
              else if (!noticesBusy && notices.isEmpty)
                MobileNote(
                  icon: Icons.notifications_none,
                  text: context.tr.noMessages,
                ),
              if (notices.isNotEmpty)
                MobileRows(
                  children: [
                    for (final notice in notices)
                      MobileMessageRow(
                        leading: const MobileContactAvatar(
                          icon: Icons.notifications_outlined,
                        ),
                        title: notice.title,
                        preview: notice.body,
                        previewLines: 2,
                        at: notice.at,
                        unread: notice.unread,
                        onTap: () => onNotice(notice.id),
                      ),
                  ],
                ),
              if (onMoreNotices != null)
                TextButton(
                  onPressed: loadingMoreNotices ? null : onMoreNotices,
                  child: Text(context.tr.messagingLoadMore),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _conversation(BuildContext context, Map<String, dynamic> row) {
    final school = row['destination'] == 'school';
    final other = guardian
        ? (school ? row['schoolName'] : row['teacherName'])
        : row['guardianName'];
    return MobileMessageRow(
      leading: MobileContactAvatar(
        name: other as String?,
        icon: school && guardian ? Icons.school_outlined : null,
      ),
      title: other ?? context.tr.messagingSchool,
      subject: [
        row['subject'] as String? ?? '',
        // A family with several children needs to know which one.
        if (row['studentName'] case final String name) name,
      ].where((part) => part.isNotEmpty).join(' · '),
      preview: row['lastMessage'] as String? ?? '',
      at: DateTime.tryParse('${row['updatedAt']}'),
      unread: row['unread'] == true,
      status: school && MobileEnquiryStatus.known(row['status'])
          ? MobileEnquiryStatus(row['status'], guardian: guardian)
          : null,
      onTap: () => context.push('/inbox/conversation/${row['id']}'),
    );
  }
}

class _NoMessages extends StatelessWidget {
  const _NoMessages();

  @override
  Widget build(BuildContext context) => MobileColors.maybeOf(context) == null
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(context.tr.messagingEmpty),
        )
      : MobileNote(icon: Icons.forum_outlined, text: context.tr.messagingEmpty);
}

class ConversationPage extends LScopedView<ConversationController> {
  const ConversationPage({
    super.key,
    required this.conversationId,
    this.framed = false,
  });
  final String conversationId;

  /// The surrounding workspace already shows a title and a back button.
  final bool framed;
  @override
  List<Object?> get args => [conversationId];

  @override
  void onConfigureScope(LevitScope scope) => scope.put<ConversationController>(
    () => ConversationController(
      session: scope.find<AppSessionController>(),
      client: scope.find<SchoolClientFactory>(),
      visible: false,
      conversationId: conversationId,
    ),
  );
  @override
  Widget buildView(BuildContext context, ConversationController controller) {
    final identity = controller.identity.value;
    final viewer = controller.session.grants.value;
    final error = controller.error.value;
    final busy = controller.busy.value;
    final data = controller.detail.value;
    final row = data?['conversation'] as Map?;
    final messages = data?['messages'] as List? ?? const [];
    final mobile = framed && MobileColors.maybeOf(context) != null;
    final page = Scaffold(
      appBar: framed
          ? null
          : AppBar(
              automaticallyImplyLeading:
                  ModalRoute.of(context) is! ModalBottomSheetRoute,
              toolbarHeight: WorkspacePageHeading.toolbarHeight(
                context,
                hasPicker: false,
              ),
              title: WorkspacePageHeading.forAppBar(
                context,
                title:
                    row?['subject'] as String? ??
                    context.tr.messagingConversations,
              ),
            ),
      body: LayoutBuilder(
        builder: (context, bounds) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (busy) const LinearProgressIndicator(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: controller.refresh,
                child: _Thread(
                  latestFirst: mobile,
                  children: [
                    if (framed && !mobile && row?['subject'] is String)
                      Semantics(
                        header: true,
                        child: Text(
                          row!['subject'] as String,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    if (row != null && !mobile)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          '${row['schoolName']} · ${row['guardianName']}\n${row['teacherName'] ?? context.tr.messagingSchool}${row['studentName'] == null ? '' : ' · ${row['studentName']}'}',
                        ),
                      ),
                    if (!mobile && row?['destination'] == 'school')
                      Padding(
                        padding: framed
                            ? const EdgeInsets.only(bottom: 16)
                            : const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(_enquiryStatus(context, row?['status'])),
                      ),
                    if (row?['destination'] == 'teacher')
                      Padding(
                        padding: framed
                            ? const EdgeInsets.only(bottom: 16)
                            : const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          context.tr.messagingOversight,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (error.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(switch (error) {
                          'CONVERSATION_CHANGED' => context.tr.messagingChanged,
                          'SEND_FAILED' => context.tr.messagingFailed,
                          _ => context.tr.messagingUnavailable,
                        }),
                      ),
                    if (data?['hasMore'] == true)
                      TextButton(
                        onPressed: () => controller.refresh(more: true),
                        child: Text(context.tr.messagingLoadMore),
                      ),
                    for (final message in messages)
                      ConversationMessageBubble(
                        key: ValueKey(message['id']),
                        outgoing: isOutgoingConversationMessage(
                          authorKind: message['authorKind'] as String,
                          authorId: message['authorId'] as String? ?? '',
                          viewerKind: viewer?.kind,
                          viewerId: viewer?.actorId,
                        ),
                        author:
                            '${message['authorKind'] == 'staff' ? '${context.tr.messagingSchoolAuthor} · ' : ''}${message['authorName']}',
                        body: message['body'] as String,
                        timestamp:
                            '${context.formatShortDate(DateTime.parse(message['createdAt'] as String))} · ${context.formatTimeOfDay(DateTime.parse(message['createdAt'] as String))}',
                      ),
                  ],
                ),
              ),
            ),
            if (row != null && (row['allowedActions'] as Map)['reply'] == true)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: bounds.maxHeight * .8),
                child: SingleChildScrollView(
                  child: _ReplyComposer(
                    key: ValueKey((identity, conversationId)),
                    controller: controller,
                    version: (row['version'] as num).toInt(),
                  ),
                ),
              )
            else if (row != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(context.tr.messagingHistory),
              ),
          ],
        ),
      ),
    );
    return ConversationActivity(
      controller: controller,
      child: mobile
          ? ColoredBox(
              color: MobileColors.of(context).frame,
              child: Column(
                children: [
                  if (row != null)
                    _heading(context, row, viewer?.kind == 'guardian'),
                  Expanded(child: MobileSheet(child: page)),
                ],
              ),
            )
          : page,
    );
  }

  /// Who the exchange is with and what about, on the frame.
  Widget _heading(BuildContext context, Map row, bool guardian) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final school = row['destination'] == 'school';
    final other = guardian
        ? (school ? row['schoolName'] : row['teacherName'])
        : row['guardianName'];
    return MobileWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(
          children: [
            ExcludeSemantics(
              child: MobileContactAvatar(
                name: other as String?,
                icon: school && guardian ? Icons.school_outlined : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      row['subject'] as String? ?? '',
                      style: text.titleMedium?.copyWith(color: colors.onFrame),
                    ),
                  ),
                  Text(
                    [
                      other ?? context.tr.messagingSchool,
                      if (row['studentName'] case final String name) name,
                    ].join(' · '),
                    style: text.bodyMedium?.copyWith(
                      color: colors.onFrameMuted,
                    ),
                  ),
                  if (school && MobileEnquiryStatus.known(row['status']))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: MobileEnquiryStatus(
                        row['status'],
                        guardian: guardian,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The exchange, oldest message first. With [latestFirst] it opens on the
/// newest message and stays there when the keyboard takes its place.
class _Thread extends StatelessWidget {
  const _Thread({required this.latestFirst, required this.children});
  final bool latestFirst;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      reverse: latestFirst,
      shrinkWrap: latestFirst,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: latestFirst ? children.reversed.toList() : children,
    );
    if (!latestFirst) return list;
    return Align(
      alignment: Alignment.topCenter,
      child: MobileWidth(child: list),
    );
  }
}

class _ReplyComposer extends StatefulWidget {
  const _ReplyComposer({
    super.key,
    required this.controller,
    required this.version,
  });
  final ConversationController controller;
  final int version;
  @override
  State<_ReplyComposer> createState() => _ReplyComposerState();
}

class _ReplyComposerState extends State<_ReplyComposer> {
  static const _limit = 10000;
  final text = TextEditingController();
  int? draftVersion;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void _changed(String value) {
    if (draftVersion == null && value.trim().isNotEmpty) {
      draftVersion = widget.version;
    }
  }

  Future<void> _send() async {
    if (text.text.trim().isEmpty) return;
    final id = await widget.controller.send({
      'conversationId': widget.controller.conversationId,
      'expectedVersion': draftVersion ?? widget.version,
      'body': text.text.trim(),
    });
    if (id != null && mounted) {
      text.clear();
      draftVersion = null;
    } else if (mounted &&
        widget.controller.error.value == 'CONVERSATION_CHANGED') {
      draftVersion =
          ((widget.controller.detail.value?['conversation'] as Map?)?['version']
                  as num?)
              ?.toInt() ??
          widget.version;
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final sending = widget.controller.sending.value;
    if (MobileColors.maybeOf(context) != null) return _bar(context, sending);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          spacing: 12,
          children: [
            TextField(
              controller: text,
              onChanged: _changed,
              enabled: !sending,
              minLines: 2,
              maxLines: 5,
              maxLength: _limit,
              decoration: InputDecoration(labelText: context.tr.messagingReply),
            ),
            FilledButton(
              onPressed: sending ? null : _send,
              child: Text(context.tr.messagingSend),
            ),
          ],
        ),
      ),
    );
  });

  /// One line that grows with the text, with the send button beside it.
  Widget _bar(BuildContext context, bool sending) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: MobileWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 8,
              children: [
                Expanded(
                  child: TextField(
                    controller: text,
                    onChanged: _changed,
                    enabled: !sending,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: _limit,
                    // The limit only matters once it is close.
                    buildCounter:
                        (
                          context, {
                          required currentLength,
                          required isFocused,
                          maxLength,
                        }) => currentLength > _limit * .9
                        ? Text('$currentLength/$maxLength')
                        : null,
                    decoration: InputDecoration(
                      hintText: context.tr.messagingReply,
                      isDense: true,
                    ),
                  ),
                ),
                IconButton.filled(
                  tooltip: context.tr.messagingSend,
                  onPressed: sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ComposeMessage extends StatefulWidget {
  const _ComposeMessage({
    super.key,
    required this.controller,
    this.studentId,
    this.studentName,
  });
  final ConversationController controller;
  final String? studentId, studentName;
  @override
  State<_ComposeMessage> createState() => _ComposeMessageState();
}

class _ComposeMessageDraft {
  Map<String, dynamic>? recipients;
  String destination = 'school';
  bool includeChild = false;
  bool busy = false;
  String? warning;
  late final String identity;
}

class _ComposeMessageState
    extends ScopedEditorState<_ComposeMessage, _ComposeMessageDraft> {
  @override
  _ComposeMessageDraft createDraft() => _ComposeMessageDraft();

  final subject = TextEditingController(), body = TextEditingController();

  @override
  void initState() {
    super.initState();
    draft.identity = widget.controller.sessionKey;
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final value = await widget.controller.recipients(widget.studentId);
      if ((mounted && editor.isCurrent) &&
          draft.identity == widget.controller.sessionKey) {
        editor.edit((draft) => draft.recipients = value);
      }
    } catch (_) {
      if (mounted && editor.isCurrent)
        editor.edit((draft) => draft.warning = 'unavailable');
    }
  }

  @override
  void dispose() {
    subject.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget buildEditor(BuildContext context) {
    if (draft.identity != widget.controller.sessionKey) {
      return const SizedBox.shrink();
    }
    final teachers = draft.recipients?['teachers'] as List? ?? const [];
    final available = draft.destination == 'school'
        ? (draft.recipients?['schoolAvailable'] == true)
        : true;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          24,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(
              context.tr.messagingNew,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (draft.recipients == null && draft.warning == null)
              const LinearProgressIndicator(),
            if (draft.recipients != null)
              DropdownButtonFormField<String>(
                initialValue: draft.destination,
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: 'school',
                    child: Text(
                      '${context.tr.messagingSchool} · ${draft.recipients!['schoolName']}',
                    ),
                  ),
                  for (final teacher in teachers)
                    DropdownMenuItem(
                      value: teacher['id'] as String,
                      child: Text(
                        '${teacher['name']} · ${(teacher['subjects'] as List).join(', ')}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: draft.busy
                    ? null
                    : (value) {
                        if (value != null) {
                          editor.edit((draft) {
                            draft.destination = value;
                            subject.clear();
                            body.clear();
                          });
                        }
                      },
              ),
            if (draft.destination != 'school')
              Text(
                '${widget.studentName ?? ''}\n${context.tr.messagingOversight}',
              ),
            if (draft.destination == 'school' && widget.studentId != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${context.tr.messagingIncludeChild} · ${widget.studentName ?? ''}',
                ),
                value: draft.includeChild,
                onChanged: draft.busy
                    ? null
                    : (value) =>
                          editor.edit((draft) => draft.includeChild = value),
              ),
            if (!available || draft.warning == 'unavailable')
              Text(context.tr.messagingUnavailable),
            TextField(
              controller: subject,
              enabled: !draft.busy,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: context.tr.messagingSubject,
              ),
            ),
            TextField(
              controller: body,
              enabled: !draft.busy,
              minLines: 4,
              maxLines: 8,
              maxLength: 10000,
              decoration: InputDecoration(labelText: context.tr.messagingBody),
            ),
            if (draft.warning != null && draft.warning != 'unavailable')
              Text(
                draft.warning == 'required'
                    ? context.tr.messagingRequired
                    : context.tr.messagingFailed,
              ),
            FilledButton(
              onPressed: draft.busy || !available
                  ? null
                  : () async {
                      if (draft.identity != widget.controller.sessionKey) {
                        subject.clear();
                        body.clear();
                        Navigator.of(context).pop();
                        return;
                      }
                      if (subject.text.trim().isEmpty ||
                          body.text.trim().isEmpty) {
                        editor.edit((draft) => draft.warning = 'required');
                        return;
                      }
                      editor.edit((draft) {
                        draft.busy = true;
                        draft.warning = null;
                      });
                      final id = await widget.controller.send({
                        'destination': draft.destination == 'school'
                            ? 'school'
                            : 'teacher',
                        if (draft.destination != 'school')
                          'teacherId': draft.destination,
                        if (draft.destination != 'school' || draft.includeChild)
                          'studentId': widget.studentId,
                        'subject': subject.text.trim(),
                        'body': body.text.trim(),
                      }, start: true);
                      if (!context.mounted) return;
                      if (draft.identity != widget.controller.sessionKey) {
                        Navigator.of(context).pop();
                        return;
                      }
                      if (id != null) {
                        Navigator.of(context).pop(id);
                      } else {
                        editor.edit((draft) {
                          draft.busy = false;
                          draft.warning = 'failed';
                        });
                      }
                    },
              child: Text(context.tr.messagingSend),
            ),
          ],
        ),
      ),
    );
  }
}

/// Refreshes conversations while their route and tab are visible in the foreground.
class ConversationActivity extends StatefulWidget {
  const ConversationActivity({
    super.key,
    required this.controller,
    required this.child,
  });
  final ConversationController controller;
  final Widget child;
  @override
  State<ConversationActivity> createState() => _ConversationActivityState();
}

class _ConversationActivityState extends State<ConversationActivity>
    with WidgetsBindingObserver {
  bool routeVisible = false;
  bool foreground = true;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    foreground = state == null || state == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    widget.controller.setActivity(
      visible: routeVisible,
      foreground: foreground,
    );
  }

  @override
  void didUpdateWidget(covariant ConversationActivity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.setActivity(visible: false, foreground: foreground);
    }
  }

  @override
  void dispose() {
    widget.controller.setActivity(visible: false, foreground: foreground);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uri = GoRouterState.of(context).uri;
    final id = widget.controller.conversationId;
    routeVisible =
        TickerMode.valuesOf(context).enabled &&
        (id == null
            ? uri.path == '/inbox' &&
                  uri.queryParameters['tab'] != 'notifications'
            : uri.pathSegments.length == 3 &&
                  uri.pathSegments[0] == 'inbox' &&
                  uri.pathSegments[1] == 'conversation' &&
                  uri.pathSegments[2] == id);
    widget.controller.setActivity(
      visible: routeVisible,
      foreground: foreground,
    );
    return widget.child;
  }
}
