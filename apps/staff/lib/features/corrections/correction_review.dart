part of 'corrections_page.dart';

class _Review extends LView<CorrectionsController> {
  const _Review();
  @override
  Widget buildView(BuildContext context, CorrectionsController c) {
    final l = context.labels, t = context.t;
    final detail = c.detail!, row = c.row!, info = detail['context'];
    final changes = correctionDiff(detail, l), legacy = legacyDiff(detail);
    final revisions = rows(row['revisions']), history = rows(detail['history']);
    final members = rows(info['students']).map((s) => s['name']).join(', ');
    final meta = <String>{
      info['teacherName'],
      info['className'],
      l.timestamp(row['createdAt']),
    }..remove('');
    final choice = c.action;
    final title = context.type.titleSmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskGroup([_status(l, row['status']), Text(meta.join(' · '))]),
        if (members.isNotEmpty && row['workflow'] != 'grades') Text(members),
        if (!c.hasNext)
          Text(
            t('Aucune autre demande en attente.', 'No other pending requests.'),
            style: context.type.bodySmall,
          ),
        DeskPanel(
          children: [
            Text(t('Motif de la demande', 'Reason for request'), style: title),
            Text(row['reason']),
            if (changes.isEmpty)
              Text(
                t(
                  'Aucun changement dans les valeurs actuelles.',
                  'No change to current values.',
                ),
              ),
            if (changes.isNotEmpty) _Changes(changes),
            if (row['legacyNeedsReview'] == true)
              Text(
                t(
                  'Vérifiez la conversion des anciennes progressions.',
                  'Review the converted progress values.',
                ),
              ),
            if (legacy.isNotEmpty)
              DeskDisclosure(
                title: t('Pourcentages d’origine', 'Original percentages'),
                summary: '${legacy.length}',
                children: [_Changes(legacy)],
              ),
          ],
        ),
        Text(t('Conséquences', 'Consequences'), style: title),
        if (c.consequences.isEmpty)
          Text(t('Aucune conséquence signalée.', 'No consequences reported.')),
        for (final key in c.consequences) Text(l.consequence(key)),
        if (c.outcome != null)
          Semantics(
            liveRegion: true,
            child: Text(l.document(c.outcome!['status'])),
          ),
        if (c.outcome?['status'] == 'failed')
          DeskGroup([
            OutlinedButton(
              onPressed: c.busy ? null : c.retryDocument,
              child: Text(t('Relancer le bulletin', 'Retry report')),
            ),
          ]),
        if (row['rejectionReason'] != null)
          Text(
            t(
              'Motif du refus · ${row['rejectionReason']}',
              'Rejection reason · ${row['rejectionReason']}',
            ),
          ),
        if (row['decidedAt'] != null)
          Text(
            t(
              'Décision du ${l.timestamp(row['decidedAt'])}',
              'Decision on ${l.timestamp(row['decidedAt'])}',
            ),
          ),
        if (c.failed)
          Semantics(
            liveRegion: true,
            child: Text(
              t(
                'Échec de la demande. Réessayez.',
                'Request failed. Try again.',
              ),
              style: TextStyle(color: context.colors.error),
            ),
          ),
        if (choice != null)
          StaffDialog(
            scroll: true,
            onDismiss: c.cancel,
            child: DeskPanel(
              children: [
                if (choice == 'reject')
                  TextField(
                    controller: c.reason,
                    minLines: 2,
                    maxLines: 5,
                    onChanged: c.updateReason,
                    decoration: InputDecoration(
                      labelText: t('Motif du refus', 'Rejection reason'),
                    ),
                  ),
                if (choice == 'approve')
                  Text(
                    t(
                      'Confirmez les conséquences ci-dessus pour approuver.',
                      'Confirm the consequences above to approve.',
                    ),
                  ),
                if (choice == 'publish')
                  Text(
                    t(
                      'Le bulletin corrigé remplacera la version publiée pour les familles.',
                      'The corrected report will replace the published version for families.',
                    ),
                  ),
                if (choice == 'withdraw')
                  Text(
                    t(
                      'Le retrait ferme cette demande sans appliquer les modifications.',
                      'Withdrawal closes this request without applying changes.',
                    ),
                  ),
                DeskGroup([
                  TextButton(
                    onPressed: c.busy ? null : c.cancel,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    onPressed: c.canSubmit ? c.submit : null,
                    child: Text(l.decision(choice)),
                  ),
                ]),
              ],
            ),
          )
        else
          DeskGroup([
            for (final key in decisions.where(c.allowed))
              if (key == 'approve')
                FilledButton(
                  onPressed: c.busy ? null : () => c.choose(key),
                  child: Text(l.decision(key)),
                )
              else
                OutlinedButton(
                  onPressed: c.busy ? null : () => c.choose(key),
                  child: Text(l.decision(key)),
                ),
          ]),
        if (revisions.isNotEmpty || history.isNotEmpty)
          DeskDisclosure(
            title: t('Historique', 'History'),
            summary: '${revisions.length + history.length}',
            children: [
              for (final revision in revisions) ...[
                const Divider(),
                Text(l.timestamp(revision['at']), style: title),
                Text(revision['reason']),
                for (final r in correctionDiff(detail, l, revision: revision))
                  Text('${r.label} · ${r.before} → ${r.proposed}'),
              ],
              for (final event in history) ...[
                const Divider(),
                Text(
                  '${l.timestamp(event['at'])} · ${l.history(event['action'])}',
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _Changes extends LView<CorrectionsController> {
  const _Changes(this.changes);
  final List<CorrectionDiff> changes;
  @override
  Widget buildView(BuildContext context, CorrectionsController controller) {
    final t = context.t;
    final old = t('Valeur actuelle', 'Current'),
        proposed = t('Proposition', 'Proposed');
    final label = context.type.labelMedium;
    final accent = TextStyle(color: context.colors.primary);
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= 480 &&
            MediaQuery.textScalerOf(context).scale(14) <= 20;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.related,
          children: [
            if (wide)
              Row(
                children: [
                  const Spacer(),
                  Expanded(child: Text(old, style: label)),
                  Expanded(child: Text(proposed, style: label)),
                ],
              ),
            for (final diff in changes) ...[
              const Divider(height: 1),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.related,
                  children: [
                    Expanded(
                      child: Text(diff.label, style: context.type.titleSmall),
                    ),
                    Expanded(child: Text(diff.before)),
                    Expanded(child: Text(diff.proposed, style: accent)),
                  ],
                )
              else ...[
                Text(diff.label, style: context.type.titleSmall),
                Text('$old · ${diff.before}'),
                Text('$proposed · ${diff.proposed}', style: accent),
              ],
            ],
          ],
        );
      },
    );
  }
}
