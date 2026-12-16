part of 'campaigns_page.dart';

class _Detail extends LScopedView<CampaignDetailController> {
  const _Detail(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<CampaignDetailController>(
        () => CampaignDetailController(
          scope.find<CampaignsController>(),
          scope.find<ShellDataController>(),
          id,
        ),
      );
  @override
  Widget buildView(BuildContext context, CampaignDetailController controller) {
    final c = controller, l = context.labels, t = context.t;
    final editing = c.modal == 'edit' && c.blocker('edit') == null;
    final primary = c.primaryAction;
    return StaffLayers(
      dialog: editing ? _Editor(detail: c) : null,
      onCancel: () => c.page.action(),
      child: StaffScrollPage(
        key: ValueKey(id),
        child: DeskPage(
          reading: true,
          title: c.data?['title'] ?? t('Campagne', 'Campaign'),
          refresh: IconButton(
            tooltip: t('Toutes les campagnes', 'All campaigns'),
            onPressed: c.busy ? null : () => c.page.open(),
            icon: const Icon(Icons.close),
          ),
          primary: c.modal != null && c.modal != 'account-profile'
              ? null
              : DeskCollectionToolbar(
                  primary: primary == null
                      ? null
                      : FilledButton(
                          onPressed: c.blocker(primary) != null
                              ? null
                              : () => c.action(primary),
                          child: Text(l.action(primary)),
                        ),
                  menu: DeskCollectionMenu(
                    label: t('Actions de la campagne', 'Campaign actions'),
                    commands: {
                      for (final key in c.actions)
                        if (key != primary)
                          l.action(key): c.blocker(key) != null
                              ? null
                              : () => c.action(key),
                      t('Actualiser', 'Refresh'): c.busy ? null : c.refresh,
                    },
                  ),
                ),
          body: result(
            context,
            c,
            (row) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                DeskGroup([
                  campaignBadge(context, row['status']),
                  Text(l.comments(row)),
                ]),
                if (c.modal case final key?
                    when key != 'account-profile' && !editing)
                  StaffDialog(
                    scroll: true,
                    onDismiss: () => c.page.action(),
                    child: _Confirmation(c, key),
                  ),
                ...[
                  if (c.guidance case final warning?)
                    Text(l.feedback(warning), style: context.type.bodySmall),
                  DeskTabs(
                    key: const ValueKey('campaign-tabs'),
                    selected: c.tab,
                    values: {for (final key in c.tabs) key: l.feedback(key)},
                    onSelected: c.select,
                  ),
                  if (c.tab == 'setup') ...[
                    Text(l.feedback('privacy')),
                    DeskGroup([
                      Text(c.period ?? l.wholeYear),
                      Text(
                        c.groups.join(' · '),
                        style: context.type.titleSmall,
                      ),
                    ]),
                    for (final k in c.dateKeys)
                      Text('${l.feedback(k)} · ${l.timestamp(row[k])}'),
                    const Divider(height: 1),
                    Text(
                      c.template?['title'] ?? row['templateTitle'],
                      style: context.type.titleMedium,
                    ),
                    if (c.template?['description'] case final String desc)
                      Text(desc),
                    for (final (i, q) in c.questions.indexed)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Desk.micro,
                        children: [
                          Text(
                            "${i + 1}. ${q['label']}",
                            style: context.type.titleSmall,
                          ),
                          if (q['description'] case final String description)
                            Text(description),
                        ],
                      ),
                  ] else
                    _Review(c, key: ValueKey(c.tab)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Confirmation extends StatelessWidget {
  const _Confirmation(this.c, this.action);
  final CampaignDetailController c;
  final String action;
  @override
  Widget build(BuildContext context) {
    final t = context.t, l = context.labels;
    final problem = c.blocker(action);
    if (problem == null && action == 'theme') return _ThemeEditor(c);
    final description = switch (action) {
      'schedule' => t(
        'Activer la campagne aux dates prévues ?',
        'Activate the campaign on the scheduled dates?',
      ),
      'open' => t(
        'Figer les destinataires et accepter les réponses dès maintenant ?',
        'Freeze the audience and start accepting responses now?',
      ),
      'close' => t(
        'Arrêter la collecte des réponses ?',
        'Stop collecting responses?',
      ),
      'cancel' => t(
        'Annuler définitivement cette campagne ?',
        'Permanently cancel this campaign?',
      ),
      'publish' => t(
        'Partager les résultats agrégés avec les enseignants concernés ?',
        'Share aggregate results with the teachers concerned?',
      ),
      'archive' => t(
        'Placer cette campagne dans les archives ?',
        'Move this campaign to the archive?',
      ),
      _ => l.feedback('lifecycle'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        Text(
          problem == null ? description : l.feedback(problem),
          style: context.type.titleMedium,
        ),
        if (action == 'schedule' && problem == null)
          Text(
            "${l.timestamp(c.data?['opensAt'])} – ${l.timestamp(c.data?['closesAt'])}",
          ),
        if (c.error case final key?)
          Text(l.feedback(key), style: TextStyle(color: context.colors.error)),
        DeskGroup([
          TextButton(
            autofocus: true,
            onPressed: c.busy ? null : () => c.action(),
            child: Text(t('Retour', 'Back')),
          ),
          if (problem == null)
            FilledButton(
              onPressed: c.busy ? null : () => c.confirm(action),
              child: Text(l.action(action)),
            ),
        ]),
      ],
    );
  }
}
