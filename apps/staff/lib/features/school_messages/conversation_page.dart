part of 'school_messages_page.dart';

class ConversationPageView extends LScopedView<ConversationController> {
  const ConversationPageView(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => ConversationController(
        scope.find<SchoolMessagesController>(),
        id,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, ConversationController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final issue = switch (c.issue) {
      ConversationIssue.review => t(
        'La conversation a changé. Relisez les nouveaux messages avant de répondre.',
        'The conversation changed. Review the latest messages before replying.',
      ),
      ConversationIssue.save => t(
        'Envoi impossible. Réessayez.',
        'Could not submit. Try again.',
      ),
      ConversationIssue.forbidden => t(
        'Action non autorisée.',
        'Action unavailable.',
      ),
      ConversationIssue.older => t(
        'Historique indisponible. Réessayez.',
        'Could not load older messages. Try again.',
      ),
      ConversationIssue.read => t(
        'Lecture non confirmée. Actualisez pour réessayer.',
        'Read receipt failed. Refresh to retry.',
      ),
      null => null,
    };
    return StaffScrollPage(
      controller: c.scroll,
      child: DeskPage(
        reading: true,
        title:
            c.data?.conversation['subject'] ??
            t('Conversation', 'Conversation'),
        primary: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: c.sending ? null : c.back,
            icon: const Icon(Icons.arrow_back, size: Desk.icon),
            label: Text(t('Conversations', 'Conversations')),
          ),
        ),
        refresh: IconButton(
          onPressed: c.sending || c.loading ? null : c.refresh,
          tooltip: t('Actualiser', 'Refresh'),
          icon: const Icon(Icons.refresh, size: Desk.icon),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            result(context, c, (data) {
              final row = data.conversation;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.inset,
                children: [
                  Text(l.participants(row), style: context.type.titleSmall),
                  DeskGroup([
                    Text(l.state(row)),
                    if (!c.reply && c.canReply)
                      FilledButton.icon(
                        onPressed: c.sending ? null : c.begin,
                        icon: const Icon(Icons.reply, size: Desk.icon),
                        label: Text(t('Répondre', 'Reply')),
                      ),
                    if (!c.reply && c.canResolve)
                      OutlinedButton(
                        onPressed: c.sending || c.loading ? null : c.resolve,
                        child: Text(t('Marquer comme résolu', 'Mark resolved')),
                      ),
                  ]),
                  if (row['destination'] == 'school' && !c.canReply)
                    Text(
                      t(
                        'Réponse indisponible pour cette conversation.',
                        'Replies are unavailable for this conversation.',
                      ),
                    ),
                  if (issue != null)
                    Text(issue, style: TextStyle(color: context.colors.error)),
                  if (c.reply && c.canReply) ...[
                    TextField(
                      autofocus: true,
                      controller: c.draft,
                      onChanged: c.change,
                      enabled: !c.sending,
                      minLines: 3,
                      maxLines: 8,
                      maxLength: 10000,
                      decoration: InputDecoration(
                        labelText: t('Votre réponse', 'Your reply'),
                        alignLabelWithHint: true,
                      ),
                    ),
                    DeskGroup([
                      FilledButton(
                        onPressed: c.canSend && !c.loading ? c.send : null,
                        child: Text(t('Envoyer', 'Send')),
                      ),
                      TextButton(
                        onPressed: c.sending ? null : c.closeReply,
                        child: Text(
                          c.issue == ConversationIssue.review
                              ? t('Revoir les messages', 'Review activity')
                              : t('Annuler', 'Cancel'),
                        ),
                      ),
                    ]),
                  ] else if (c.reply)
                    DeskGroup([
                      TextButton(
                        onPressed: c.closeReply,
                        child: Text(t('Fermer', 'Close')),
                      ),
                    ]),
                  if (data.more)
                    TextButton(
                      onPressed: c.loading || c.sending ? null : c.older,
                      child: Text(t('Messages précédents', 'Older messages')),
                    ),
                  for (final message in data.messages)
                    _Message(
                      message,
                      row['destination'],
                      key: ValueKey(message['sequence']),
                    ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.message, this.destination, {super.key});
  final Json message;
  final String destination;
  @override
  Widget build(BuildContext context) {
    final outgoing =
        message['authorKind'] ==
        (destination == 'teacher' ? 'teacher' : 'staff');
    final author = message['authorKind'] == 'staff'
        ? '${context.labels.label('school')} · ${message['authorName']}'
        : message['authorName'];
    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: outgoing
                ? context.colors.primaryContainer
                : context.colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(Desk.related),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Desk.inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.related,
              children: [
                Text(author, style: context.type.titleSmall),
                SelectionArea(child: Text(message['body'])),
                Text(
                  context.labels.timestamp(message['createdAt']),
                  style: context.type.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
