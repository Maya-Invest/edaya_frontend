part of 'billing_page.dart';

class _ChargePage extends LScopedView<ChargeController> {
  const _ChargePage(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => ChargeController(scope.find<BillingController>(), id));
  }

  @override
  Widget buildView(BuildContext context, ChargeController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final data = c.data;
    final action = c.action;
    if (action != null && c.allowed(action)) {
      if (action == ChargeAction.payment) {
        return PaymentForm(
          c.charge,
          visible: () => c.paymentVisible,
          chargeId: c.id,
          cancel: c.parent.close,
          saved: c.saved,
        );
      }
      return ChargeActionForm(action, key: ValueKey(action));
    }
    return SingleChildScrollView(
      child: DeskPage(
        reading: true,
        title: data?.charge['studentName'] ?? t('Facture', 'Invoice'),
        refresh: IconButton(
          tooltip: t('Actualiser', 'Refresh'),
          onPressed: c.refresh,
          icon: const Icon(Icons.refresh, size: Desk.icon),
        ),
        primary: TextButton.icon(
          icon: const Icon(Icons.arrow_back, size: Desk.icon),
          onPressed: c.parent.view,
          label: Text(t('Facturation', 'Billing')),
        ),
        body: result(context, c, (data) {
          final r = data.charge;
          final money = c.service.fees.currency;
          String show(int amount) => money.format(amount, l.language);
          final accepted = data.accepted;
          final installments = c.installments;
          final other = ChargeAction.values.skip(2).where(c.allowed).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskGroup([
                Text(r['label'], style: context.type.titleLarge),
                Text(l.bill(r['status'])),
              ]),
              if (action != null || c.parent.assigning)
                DeskGroup([
                  Text(
                    t(
                      'Cette opération est indisponible.',
                      'This action is unavailable.',
                    ),
                  ),
                  TextButton(
                    onPressed: c.parent.close,
                    child: Text(t('Retour', 'Back')),
                  ),
                ]),
              if (c.allowed(ChargeAction.payment) ||
                  c.allowed(ChargeAction.allocate) ||
                  other.isNotEmpty)
                DeskGroup([
                  if (c.allowed(ChargeAction.payment))
                    FilledButton(
                      onPressed: () => c.open(ChargeAction.payment),
                      child: Text(l.actionLabel(ChargeAction.payment)),
                    ),
                  if (c.allowed(ChargeAction.allocate))
                    OutlinedButton(
                      onPressed: () => c.open(ChargeAction.allocate),
                      child: Text(l.actionLabel(ChargeAction.allocate)),
                    ),
                  if (other.length == 1)
                    TextButton(
                      onPressed: () => c.open(other.single),
                      style: other.single == ChargeAction.cancel
                          ? TextButton.styleFrom(
                              foregroundColor: context.colors.error,
                            )
                          : null,
                      child: Text(l.actionLabel(other.single)),
                    )
                  else if (other.isNotEmpty)
                    PopupMenuButton<ChargeAction>(
                      tooltip: t('Autres actions', 'More actions'),
                      onSelected: c.open,
                      itemBuilder: (_) => [
                        for (final mode in other)
                          PopupMenuItem(
                            value: mode,
                            child: Text(
                              l.actionLabel(mode),
                              style: mode == ChargeAction.cancel
                                  ? TextStyle(color: context.colors.error)
                                  : null,
                            ),
                          ),
                      ],
                      icon: const Icon(Icons.more_horiz, size: Desk.icon),
                    ),
                ]),
              if (c.mayIssue)
                if (c.invoice == InvoiceIssueState.requested)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      t(
                        'Facture du compte demandée.',
                        'Account invoice requested.',
                      ),
                    ),
                  )
                else
                  DeskGroup([
                    TextButton.icon(
                      onPressed: c.invoice == InvoiceIssueState.creating
                          ? null
                          : () => c.issue(l.language),
                      icon: const Icon(
                        Icons.picture_as_pdf_outlined,
                        size: Desk.icon,
                      ),
                      label: Text(
                        t(
                          'Facture des frais en attente',
                          'Invoice all open charges',
                        ),
                      ),
                    ),
                    if (c.invoice == InvoiceIssueState.failed)
                      Text(
                        t(
                          'Demande non confirmée. Réessayez.',
                          'Request not confirmed. Try again.',
                        ),
                      ),
                  ]),
              DeskTabs(
                values: {
                  'overview': t('Vue d’ensemble', 'Overview'),
                  'payments': t('Paiements', 'Payments'),
                  'history': t('Historique', 'History'),
                },
                selected: c.tab,
                onSelected: c.selectTab,
              ),
              if (c.tab != 'overview')
                ChargeActivity(c.tab, key: ValueKey((r, c.tab)))
              else ...[
                DeskGroup([
                  for (final (key, title) in [
                    if (r['expectedAmount'] != r['netAmount'])
                      (
                        'expectedAmount',
                        t('Montant initial', 'Original amount'),
                      ),
                    if (r['adjustedAt'] != null)
                      ('adjustmentAmount', t('Ajustement', 'Adjustment')),
                    if (r['waivedAt'] != null)
                      ('waiverAmount', t('Remise', 'Waiver')),
                    if (c.paid > 0 && c.due > 0) ('netAmount', l.bill('net')),
                    if (c.paid > 0) ('allocatedAmount', l.bill('applied')),
                    (
                      'remaining',
                      c.paid == 0 && c.due > 0
                          ? t('Total dû', 'Total due')
                          : l.bill('remaining'),
                    ),
                    if (c.balance > 0)
                      (
                        'availableCredit',
                        t('Crédit disponible', 'Available credit'),
                      ),
                  ])
                    SizedBox(
                      width: Desk.facet,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Desk.micro,
                        children: [
                          Text(title, style: context.type.bodySmall),
                          Text(show(r[key]), style: context.type.titleLarge),
                        ],
                      ),
                    ),
                ]),
                for (final (key, by, at, label) in [
                  (
                    'adjustmentReason',
                    'adjustedById',
                    'adjustedAt',
                    t('Ajustement', 'Adjustment'),
                  ),
                  (
                    'waiverReason',
                    'waivedById',
                    'waivedAt',
                    t('Remise', 'Waiver'),
                  ),
                  (
                    'cancellationReason',
                    'cancelledById',
                    'cancelledAt',
                    t('Annulation', 'Cancellation'),
                  ),
                ])
                  if (r[at] != null)
                    Text([label, ?r[key], ?r[by], l.date(r[at])].join(' · ')),
                const Divider(height: 1),
                Text(
                  t('Échéances', 'Installments'),
                  style: context.type.titleMedium,
                ),
                if (installments.isEmpty) Text(l.date(r['dueDate'])),
                for (final row in installments)
                  DeskGroup([
                    SizedBox(
                      width: Desk.facet,
                      child: Text(row['label'], style: context.type.titleSmall),
                    ),
                    SizedBox(
                      width: Desk.facet,
                      child: Text(l.date(row['dueDate'])),
                    ),
                    if (installments.length > 1)
                      SizedBox(
                        width: Desk.facet,
                        child: Text(show(row['expectedAmount'])),
                      ),
                    if (installments.length > 1) Text(l.bill(row['status'])),
                    if (installments.length > 1 && row['status'] == 'partial')
                      Text(
                        t(
                          '${show(row["paid"])} payés',
                          '${show(row["paid"])} paid',
                        ),
                      ),
                  ]),
                if (installments.length > 1 &&
                    (r['adjustedAt'] != null || r['waivedAt'] != null))
                  Text(
                    t(
                      'Les échéances indiquent les montants avant réduction.',
                      'Installments show amounts before reductions.',
                    ),
                    style: context.type.bodySmall,
                  ),
                if (accepted != null) ...[
                  const Divider(height: 1),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: c.toggleTerms,
                      icon: Icon(
                        c.terms ? Icons.expand_less : Icons.expand_more,
                        size: Desk.icon,
                      ),
                      label: Text(t('Conditions acceptées', 'Accepted terms')),
                    ),
                  ),
                  if (c.terms) ...[
                    Text(
                      t(
                        'Attribution le ${l.date(accepted["enrolledAt"])}',
                        'Assigned on ${l.date(accepted["enrolledAt"])}',
                      ),
                    ),
                    if (accepted['acceptedTerms']['name'] != r['label'])
                      Text(accepted['acceptedTerms']['name']),
                    if (accepted['acceptedTerms']['price'] !=
                        r['expectedAmount'])
                      Text(show(accepted['acceptedTerms']['price'])),
                    if (accepted['acceptedTerms']['billingTerms']['singleDueDate'] !=
                        null)
                      Text(
                        l.date(
                          accepted['acceptedTerms']['billingTerms']['singleDueDate'],
                        ),
                      ),
                    for (final row in rows(
                      accepted['acceptedTerms']['installmentTemplates'] ?? [],
                    ))
                      Text(
                        [
                          row['label'],
                          '${row["percentage"]}%',
                          l.date(row['dueDate']),
                        ].join(' · '),
                      ),
                    if (accepted['cancelledAt'] != null)
                      Text(
                        [
                          l.date(accepted['cancelledAt']),
                          ?accepted['cancelledById'],
                          ?accepted['cancellationReason'],
                        ].join(' · '),
                      ),
                  ],
                ],
              ],
            ],
          );
        }),
      ),
    );
  }
}
