part of 'announcements_page.dart';

class _Detail extends LScopedView<AudienceNamesController> {
  const _Detail(this.row, {super.key});
  final Json row;
  @override
  List<Object?> get args => [row['id']];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => AudienceNamesController(scope.find<AnnouncementsController>(), row),
    );
  }

  @override
  Widget buildView(BuildContext context, AudienceNamesController controller) {
    final c = controller.page;
    final t = context.t;
    final targets = audience(row);
    final editing = c.manage && row['status'] == 'draft';
    final l = context.labels;
    return SingleChildScrollView(
      child: DeskPage(
        title: row['title'],
        reading: true,
        primary: TextButton.icon(
          onPressed: c.back,
          icon: const Icon(Icons.arrow_back, size: Desk.icon),
          label: Text(
            c.origin != null
                ? t('Retour au message', 'Back to message')
                : t('Annonces', 'Announcements'),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            _Summary(row),
            SelectionArea(
              child: Text(row['content'], style: context.type.bodyLarge),
            ),
            const Divider(height: 1),
            DeskCollectionToolbar(
              summary: l.targets(targets.length),
              primary: editing
                  ? FilledButton(
                      onPressed: c.canPublish
                          ? () => c.open(AnnouncementAction.publish)
                          : null,
                      child: Text(t('Publier', 'Publish')),
                    )
                  : null,
              menu: DeskCollectionMenu(
                label: t('Actions de l’annonce', 'Announcement actions'),
                commands: {
                  if (editing) ...{
                    t('Ajouter un destinataire', 'Add recipient'): () =>
                        c.open(AnnouncementAction.target),
                    t('Modifier', 'Edit'): () =>
                        c.open(AnnouncementAction.edit),
                    t('Supprimer', 'Delete'): () =>
                        c.open(AnnouncementAction.delete),
                  },
                  if (c.manage && row['status'] == 'published')
                    t('Archiver', 'Archive'): () =>
                        c.open(AnnouncementAction.archive),
                },
              ),
            ),
            if (editing && !c.canPublish)
              Text(
                targets.isEmpty
                    ? t(
                        'Ajoutez un destinataire avant de publier.',
                        'Add a recipient before publishing.',
                      )
                    : t(
                        'Vous ne pouvez pas publier pour ce public.',
                        'You cannot publish to this audience.',
                      ),
              ),
            for (final target in targets)
              Row(
                children: [
                  Expanded(
                    child: Text(l.target(target, controller.label(target))),
                  ),
                  if (editing)
                    IconButton(
                      onPressed: () =>
                          c.open(AnnouncementAction.remove, target['id']),
                      tooltip: t('Retirer le destinataire', 'Remove recipient'),
                      icon: const Icon(
                        Icons.person_remove_outlined,
                        size: Desk.icon,
                      ),
                    ),
                ],
              ),
            if (c.history) ...[
              const Divider(height: 1),
              DeskCollectionToolbar(
                heading: t('Historique des envois', 'Delivery history'),
                expanded: c.showHistory,
                onToggle: c.toggleHistory,
              ),
              if (c.showHistory) _History(row, key: ValueKey(row['id'])),
            ],
          ],
        ),
      ),
    );
  }
}

class _History extends LScopedView<DeliveryHistoryController> {
  const _History(this.row, {super.key});
  final Json row;
  @override
  List<Object?> get args => [row['id']];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => DeliveryHistoryController(
        scope.find<AnnouncementsController>(),
        row['id'],
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, DeliveryHistoryController controller) {
    final l = context.labels;
    final t = context.t;
    return result(
      context,
      controller,
      (items) => items.isEmpty
          ? Text(t('Aucun envoi.', 'No deliveries yet.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in items)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      r['label'] ?? t('Accès restreint', 'Restricted'),
                    ),
                    subtitle: Text(l.word(r['status'])),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (r['title'] != null && r['title'] != row['title'])
                        SelectionArea(child: Text(r['title'])),
                      if (r['body'] != null && r['body'] != row['content'])
                        SelectionArea(child: Text(r['body'])),
                      if (r['failureReason'] != null)
                        Text(
                          r['failureReason'],
                          style: TextStyle(color: context.colors.error),
                        ),
                      if (r['sentAt'] != null)
                        Text('${t('Envoi', 'Sent')} · ${l.date(r['sentAt'])}'),
                      if (r['readAt'] != null)
                        Text(
                          '${t('Lecture', 'Read')} · ${l.date(r['readAt'])}',
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}
