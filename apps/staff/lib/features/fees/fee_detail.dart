part of 'fees_page.dart';

class _Detail extends LView<FeesController> {
  const _Detail(this.fee, {super.key});
  final Fee fee;
  @override
  Widget buildView(BuildContext context, FeesController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final category = l.label(fee.category);
    return StaffScrollPage(
      child: DeskPage(
        title: fee.name,
        reading: true,
        refresh: IconButton(
          tooltip: t('Actualiser', 'Refresh'),
          onPressed: c.refresh,
          icon: const Icon(Icons.refresh, size: Desk.icon),
        ),
        primary: TextButton.icon(
          onPressed: c.view,
          icon: const Icon(Icons.arrow_back, size: Desk.icon),
          label: Text(t('Catalogue', 'All fees')),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.inset,
          children: [
            DeskGroup([
              _amount(
                context,
                fee.currency.format(fee.price, l.language),
                metric: true,
              ),
              if (category != fee.name) Text(category),
              Text(l.status(fee.status)),
              if (fee.shortName != fee.name) Text(fee.shortName),
            ]),
            if (fee.description.isNotEmpty) Text(fee.description),
            if (c.manage || c.assignable)
              DeskGroup([
                if (c.assignable)
                  FilledButton(
                    onPressed: c.startAssignment,
                    child: Text(t('Attribuer les frais', 'Assign fee')),
                  ),
                if (c.manage)
                  for (final action in fee.actions)
                    OutlinedButton(
                      onPressed: () => c.view(fee, action),
                      child: Text(l.action(action)),
                    ),
              ]),
            if (c.payments) ...[
              const Divider(height: 1),
              _Overview(fee.id),
              DeskGroup([
                for (final (due, label) in [
                  (null, t('Toutes les factures', 'All invoices')),
                  ('outstanding', t('Solde dû', 'Outstanding invoices')),
                  ('overdue', t('En retard', 'Overdue invoices')),
                ])
                  TextButton(
                    onPressed: () => c.billing(due),
                    child: Text(label),
                  ),
              ]),
            ],
            const Divider(height: 1),
            Text(
              t('Échéancier', 'Payment schedule'),
              style: context.type.titleMedium,
            ),
            if (fee.installments.isEmpty)
              Text(
                fee.dueDate.isEmpty
                    ? t('Aucune échéance', 'No due date')
                    : l.date(fee.dueDate),
              ),
            for (final row in fee.installments)
              DeskGroup([
                Text(row['label']),
                Text('${row["percentage"]}%'),
                if (row['dueDate'] != null)
                  Text(l.date(Fee.day(row['dueDate']))),
              ]),
            Text(
              t(
                'Les modifications ne concernent que les nouvelles factures.',
                'Edits apply only to new invoices.',
              ),
              style: context.type.bodySmall,
            ),
            const Divider(height: 1),
            Text(
              t(
                'Facturation · ${l.label(fee.mode)}',
                'Billing · ${l.label(fee.mode)}',
              ),
              style: context.type.titleMedium,
            ),
            _Runs(fee),
          ],
        ),
      ),
    );
  }
}

class _Runs extends LScopedView<FeeRunsController> {
  const _Runs(this.fee);
  final Fee fee;
  @override
  List<Object?> get args => [fee];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => FeeRunsController(scope.find<FeesController>(), fee));
  }

  @override
  Widget buildView(BuildContext context, FeeRunsController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final retry = t('Réessayer', 'Retry');
    String status(String value) => switch (value) {
      'running' => t('En cours', 'Running'),
      'completed' => t('Terminé', 'Complete'),
      'pending' => t('En attente', 'Pending'),
      'failed' => t('Échec', 'Failed'),
      _ => '—',
    };
    return result(
      context,
      c,
      (runs) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Desk.related,
        children: [
          DeskCollectionToolbar(
            heading: t('Facturations automatiques', 'Automatic billing runs'),
            summary: context.labels.resultCount(runs.length),
          ),
          if (fee.mode == 'matching') ...[
            Text(c.criteria(true) ?? t('Tous les niveaux', 'All grade levels')),
            Text(
              c.criteria(false) ??
                  t('Tous les statuts de placement', 'All placement statuses'),
            ),
          ],
          if (c.page.retrying)
            StaffDialog(
              scroll: true,
              onDismiss: c.page.close,
              child: DeskPanel(
                children: [
                  Text(
                    c.retryId == null
                        ? t(
                            'Relance indisponible.',
                            'This run cannot be retried.',
                          )
                        : t(
                            'Relancer la facturation des élèves manquants ?',
                            'Retry billing for students without this charge?',
                          ),
                  ),
                  if (c.failed)
                    _error(
                      context,
                      t('Relance non confirmée.', 'Retry not confirmed.'),
                    ),
                  DeskGroup([
                    TextButton(
                      autofocus: true,
                      onPressed: c.busy ? null : c.page.close,
                      child: Text(t('Annuler', 'Cancel')),
                    ),
                    if (c.retryId != null)
                      FilledButton(
                        onPressed: c.busy ? null : c.confirm,
                        child: Text(retry),
                      ),
                  ]),
                ],
              ),
            ),
          if (runs.isEmpty)
            Text(
              t('Aucun traitement automatique.', 'No automatic billing runs.'),
              style: context.type.bodySmall,
            ),
          for (final row in runs)
            DeskGroup([
              Text(status(row['status'])),
              Text(
                DateFormat.yMMMd(
                  l.language,
                ).add_Hm().format(DateTime.parse(row['createdAt']).toLocal()),
              ),
              Text(
                t(
                  '${row["createdCount"]} créées · ${row["skippedCount"]} ignorées',
                  '${row["createdCount"]} created · ${row["skippedCount"]} skipped',
                ),
              ),
              if (row['status'] == 'failed' && c.canRetry && !c.page.retrying)
                OutlinedButton(
                  onPressed: c.busy ? null : () => c.request(row['id']),
                  child: Text(retry),
                ),
            ]),
        ],
      ),
    );
  }
}
