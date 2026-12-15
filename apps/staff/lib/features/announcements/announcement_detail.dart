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
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            _Summary(row),
            SelectionArea(
              child: Text(row['content'], style: context.type.bodyLarge),
            ),
            DeskGroup([
              TextButton.icon(
                onPressed: c.back,
                icon: const Icon(Icons.arrow_back, size: Desk.icon),
                label: Text(
                  c.origin != null
                      ? t('Retour au message', 'Back to message')
                      : t('Annonces', 'Announcements'),
                ),
              ),
              if (editing) ...[
                OutlinedButton(
                  onPressed: () => c.open(AnnouncementAction.edit),
                  child: Text(t('Modifier', 'Edit')),
                ),
                FilledButton(
                  onPressed: c.canPublish
                      ? () => c.open(AnnouncementAction.publish)
                      : null,
                  child: Text(t('Publier', 'Publish')),
                ),
                TextButton(
                  onPressed: () => c.open(AnnouncementAction.delete),
                  child: Text(
                    t('Supprimer', 'Delete'),
                    style: TextStyle(color: context.colors.error),
                  ),
                ),
              ],
              if (c.manage && row['status'] == 'published')
                OutlinedButton(
                  onPressed: () => c.open(AnnouncementAction.archive),
                  child: Text(t('Archiver', 'Archive')),
                ),
            ]),
            const Divider(height: 1),
            DeskGroup([
              Text(l.targets(targets.length), style: context.type.titleMedium),
              if (editing)
                OutlinedButton.icon(
                  onPressed: () => c.open(AnnouncementAction.target),
                  icon: const Icon(Icons.add, size: Desk.icon),
                  label: Text(t('Ajouter un destinataire', 'Add recipient')),
                ),
            ]),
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
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: c.toggleHistory,
                  icon: Icon(
                    c.showHistory ? Icons.expand_less : Icons.expand_more,
                  ),
                  label: Text(t('Historique des envois', 'Delivery history')),
                ),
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
