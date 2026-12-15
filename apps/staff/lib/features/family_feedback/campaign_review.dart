part of 'campaigns_page.dart';

class _Review extends LScopedView<ReviewController> {
  const _Review(this.detail, {super.key});
  final CampaignDetailController detail;
  @override
  List<Object?> get args => [detail.id, detail.tab];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ReviewController>(
    () => switch (detail.tab) {
      'audience' => AudienceController(detail),
      'moderation' => ModerationController(detail),
      _ => ResultsController(detail),
    },
  );
  @override
  Widget buildView(BuildContext context, ReviewController controller) {
    final c = controller, t = context.t, l = context.labels;
    final empty = t(
      'Aucune cible pour cette campagne.',
      'This campaign has no targets.',
    );
    final targets = detail.targets;
    if (c is AudienceController) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          result(context, c, (row) => _Projection(row)),
          DeskCollectionToolbar(
            heading: t('Attributions à l’ouverture', 'Assignments at opening'),
            summary: context.labels.resultCount(targets.length),
          ),
          if (targets.isEmpty)
            Text(
              t(
                'Les attributions sont figées à l’ouverture de la campagne.',
                'Teacher assignments are recorded when the campaign opens.',
              ),
            )
          else ...[
            for (final target in targets)
              DeskGroup([
                Text(targetName(target)),
                Text(progress(target), style: context.type.titleSmall),
              ]),
          ],
        ],
      );
    }
    if (c is ModerationController) {
      if (c.blocked != null && c.blocked != 'empty') {
        return Text(l.feedback(c.blocked!));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskCollectionToolbar(
            heading: t('Cibles', 'Targets'),
            summary: context.labels.resultCount(targets.length),
          ),
          if (targets.isEmpty) Text(empty),
          RadioGroup<String>(
            groupValue: c.selected,
            onChanged: (id) {
              if (id != null) c.select(id);
            },
            child: Column(
              children: [
                for (final target in targets)
                  if (target['canModerate'] == true)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      selected: target['id'] == c.selected,
                      value: target['id'],
                      title: Text(targetName(target)),
                      subtitle: Text(
                        [
                          "${t('Commentaires', 'Comments')} · ${target['commentCount']}",
                          if (target['themeDraft'] != null)
                            t('Synthèse', 'Themes'),
                        ].join(' · '),
                      ),
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.lock_outline, size: Desk.icon),
                      title: Text(targetName(target)),
                      subtitle: Text(t('Restreint', 'Restricted')),
                    ),
              ],
            ),
          ),
          if (c.canLoad) ...[
            if (c.target?['themeDraft'] case final String summary)
              Text(summary),
            result(context, c, (data) {
              final comments = rows(data['comments'] ?? []);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Desk.related,
                children: [
                  DeskCollectionToolbar(
                    heading: t(
                      'Commentaires confidentiels',
                      'Private comments',
                    ),
                    summary: context.labels.resultCount(comments.length),
                  ),
                  if (comments.isEmpty)
                    Text(t('Aucun commentaire.', 'No comments.')),
                  for (final comment in comments) ...[
                    const Divider(height: 1),
                    if (comment['createdAt'] != null)
                      Text(
                        l.timestamp(comment['createdAt']),
                        style: context.type.bodySmall,
                      ),
                    Text(comment['comment']),
                  ],
                ],
              );
            }),
          ],
        ],
      );
    }
    if (c is! ResultsController || !c.canLoad) {
      return Text(
        t(
          'Les résultats seront disponibles après la clôture.',
          'Results become available after the campaign closes.',
        ),
      );
    }
    final hidden = t('Masqué', 'Withheld');
    return result(
      context,
      c,
      (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskCollectionToolbar(
            summary: context.labels.resultCount(c.visible.length),
            filter: c.targets.length > 1
                ? SizedBox(
                    width: Desk.search,
                    child: _Select(
                      label: t('Cible', 'Target'),
                      value: c.selected ?? '',
                      items: {
                        '': t('Toutes les cibles', 'All targets'),
                        for (final v in c.targets) v['targetId']: targetName(v),
                      },
                      change: c.select,
                    ),
                  )
                : null,
            resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
            reset: c.filtering ? () => c.select('') : null,
          ),
          if (c.visible.isEmpty) Text(empty),
          if (c.hasSuppression)
            Text(
              t(
                'Les résultats sont masqués si le nombre de réponses ne garantit pas la confidentialité.',
                'Results are withheld when too few people responded to protect their privacy.',
              ),
            ),
          for (final target in c.visible) ...[
            if (!c.filtering)
              Text(targetName(target), style: context.type.titleMedium),
            DeskGroup([
              Text(
                "${progress(target)} ${t('réponses', 'responses')} · ${(target['responseRate'] * 100).round()}%",
              ),
              if (target['overallSuppressed'] != false)
                DeskStatus(hidden, tone: DeskTone.neutral),
            ]),
            if (target['overallSuppressed'] == false) ...[
              for (final q in rows(target['questions'])) ...[
                Text(q['questionLabel'], style: context.type.titleSmall),
                if (!c.shown(target, q))
                  Text(hidden)
                else ...[
                  DeskGroup([
                    for (int i = 1; i <= 5; i++)
                      Text(
                        "${t('Note', 'Score')} $i · ${q['distribution']['$i'] ?? 0}",
                      ),
                  ]),
                  Text(
                    t(
                      "${q['nScored']} notes · ${q['nCannotAssess']} sans avis",
                      "${q['nScored']} scored · ${q['nCannotAssess']} unable to assess",
                    ),
                  ),
                ],
              ],
              if (c.themes(target)) ...[
                Text(t('Synthèse', 'Themes'), style: context.type.titleSmall),
                Text(target['themes']),
              ],
            ],
            const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _ThemeEditor extends LScopedView<ThemeController> {
  const _ThemeEditor(this.detail);
  final CampaignDetailController detail;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<ThemeController>(() => ThemeController(detail, confirmDiscard));
  @override
  Widget buildView(BuildContext context, ThemeController controller) {
    final c = controller, t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          t(
            'Résumez les thèmes récurrents sans identifier les familles.',
            'Summarize common themes without identifying any family.',
          ),
        ),
        if (detail.permitted.length == 1)
          Text(targetName(detail.permitted.single))
        else
          _Select(
            label: t('Cible', 'Target'),
            value: c.id,
            items: {for (final v in detail.permitted) v['id']: targetName(v)},
            change: c.busy ? null : c.select,
          ),
        TextField(
          controller: c.field,
          minLines: 4,
          maxLines: 9,
          enabled: !c.busy,
          onChanged: c.change,
          decoration: InputDecoration(labelText: t('Synthèse', 'Themes')),
        ),
        if (c.failed) Text(context.labels.feedback('save')),
        DeskGroup([
          FilledButton(
            onPressed: c.ready ? c.save : null,
            child: Text(t('Enregistrer', 'Save')),
          ),
          TextButton(
            onPressed: c.busy ? null : () => detail.action(),
            child: Text(t('Retour', 'Back')),
          ),
        ]),
      ],
    );
  }
}
