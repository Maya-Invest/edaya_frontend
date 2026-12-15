part of 'announcements_page.dart';

class AnnouncementForm extends LScopedView<AnnouncementActionController> {
  const AnnouncementForm(this.request, {super.key});
  final ActionRequest request;
  @override
  List<Object?> get args => [
    request.action,
    request.item?['id'],
    request.target?['id'],
  ];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => AnnouncementActionController(
        scope.find<AnnouncementsController>(),
        request,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    AnnouncementActionController controller,
  ) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final (title, submit) = switch (c.action) {
      AnnouncementAction.create => (
        t('Nouvelle annonce', 'New announcement'),
        t('Enregistrer le brouillon', 'Save draft'),
      ),
      AnnouncementAction.edit => (
        t('Modifier l’annonce', 'Edit announcement'),
        t('Enregistrer', 'Save'),
      ),
      AnnouncementAction.target => (
        t('Ajouter un destinataire', 'Add recipient'),
        t('Ajouter', 'Add'),
      ),
      AnnouncementAction.remove => (
        t('Retirer ce destinataire ?', 'Remove this recipient?'),
        t('Retirer', 'Remove'),
      ),
      AnnouncementAction.publish => (
        t('Publier cette annonce ?', 'Publish this announcement?'),
        t('Publier', 'Publish'),
      ),
      AnnouncementAction.archive => (
        t('Archiver cette annonce ?', 'Archive this announcement?'),
        t('Archiver', 'Archive'),
      ),
      AnnouncementAction.delete => (
        t('Supprimer ce brouillon ?', 'Delete this draft?'),
        t('Supprimer', 'Delete'),
      ),
    };
    final issue = switch (c.issue) {
      AnnouncementIssue.access => t('Accès refusé.', 'Access denied.'),
      AnnouncementIssue.options => t(
        'Destinataires indisponibles.',
        'Recipients unavailable.',
      ),
      AnnouncementIssue.conflict => t(
        'Cette annonce a changé ou reste liée à d’autres données.',
        'This announcement changed or has dependent records.',
      ),
      AnnouncementIssue.save => t(
        'Enregistrement impossible. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    return SingleChildScrollView(
      child: DeskPage(
        reading: true,
        title: title,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (c.composing) ...[
              TextField(
                controller: c.title,
                enabled: !c.saving,
                onChanged: c.changed,
                decoration: InputDecoration(labelText: t('Objet', 'Subject')),
              ),
              _Choice(
                l.word('priority'),
                c.priority,
                priorities,
                c.saving ? null : c.priorityChanged,
              ),
              TextField(
                controller: c.content,
                enabled: !c.saving,
                onChanged: c.changed,
                minLines: 6,
                maxLines: null,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  alignLabelWithHint: true,
                ),
              ),
              if (c.action == AnnouncementAction.create)
                Text(
                  t(
                    'Ajoutez les destinataires après avoir enregistré le brouillon.',
                    'Add recipients after saving your draft.',
                  ),
                  style: context.type.bodySmall,
                ),
            ] else ...[
              Text(request.item!['title'], style: context.type.titleMedium),
              if (c.adding) ...[
                _Choice(
                  t('Public', 'Audience'),
                  c.kind,
                  recipients,
                  c.saving ? null : c.changeKind,
                ),
                if (c.loading)
                  const LinearProgressIndicator()
                else if (c.needsChoice && issue == null) ...[
                  if (c.choice case final value?)
                    DeskGroup([
                      Text(value['label']),
                      TextButton(
                        onPressed: c.saving ? null : () => c.select(null),
                        child: Text(t('Changer', 'Change')),
                      ),
                    ])
                  else ...[
                    TextField(
                      controller: c.search,
                      onChanged: c.findChoice,
                      decoration: InputDecoration(
                        labelText: t('Rechercher par nom', 'Search by name'),
                      ),
                    ),
                    if (c.options.isEmpty)
                      Text(t('Aucun résultat.', 'No results.')),
                    for (final option in c.options)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: () => c.select(option),
                          child: Text(option['label']),
                        ),
                      ),
                  ],
                ],
                if (c.duplicate)
                  Text(
                    t(
                      'Ce destinataire figure déjà dans la liste.',
                      'This recipient is already included.',
                    ),
                  ),
              ],
              if (c.action == AnnouncementAction.publish) ...[
                Text(request.item!['content']),
                if (!c.page.canPublish)
                  Text(
                    t(
                      'Vérifiez les destinataires et vos droits d’envoi.',
                      'Check recipients and your sending permissions.',
                    ),
                  ),
              ],
              if (c.action == AnnouncementAction.publish ||
                  c.action == AnnouncementAction.remove)
                _ConfirmAudience(request),
              if (c.action == AnnouncementAction.delete)
                Text(
                  c.valid || c.saving
                      ? t(
                          'Cette suppression est définitive.',
                          'This permanently deletes the draft.',
                        )
                      : t(
                          'Retirez les destinataires avant de supprimer cette annonce.',
                          'Remove recipients before deleting this announcement.',
                        ),
                ),
              if (c.action == AnnouncementAction.archive)
                Text(
                  t(
                    'L’annonce ne sera plus visible pour les destinataires.',
                    'Recipients will no longer see this announcement.',
                  ),
                ),
            ],
            if (issue != null)
              Text(issue, style: TextStyle(color: context.colors.error)),
            if (c.issue == AnnouncementIssue.options)
              TextButton(
                onPressed: () => c.changeKind(c.kind),
                child: Text(t('Réessayer', 'Retry')),
              ),
            DeskGroup([
              FilledButton(
                onPressed: c.valid ? c.save : null,
                child: Text(submit),
              ),
              OutlinedButton(
                onPressed: c.saving ? null : c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _ConfirmAudience extends LScopedView<AudienceNamesController> {
  const _ConfirmAudience(this.request);
  final ActionRequest request;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => AudienceNamesController(
        scope.find<AnnouncementsController>(),
        request.item!,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, AudienceNamesController controller) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in audience(request.item!))
            if (request.target == null || request.target == row)
              Text(context.labels.target(row, controller.label(row))),
        ],
      );
}
