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
    return StaffLayers(
      onCancel: c.parent.close,
      dialog: action == null || !c.allowed(action)
          ? null
          : action == ChargeAction.payment
          ? PaymentForm(
              c.charge,
              visible: () => c.paymentVisible,
              chargeId: c.id,
              cancel: c.parent.close,
              saved: c.saved,
            )
          : ChargeActionForm(action, key: ValueKey(action)),
      child: StaffScrollPage(
        child: DeskPage(
          reading: true,
          title: data?.charge['studentName'] ?? t('Facture', 'Invoice'),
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
            final payment = c.allowed(ChargeAction.payment);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                DeskCollectionToolbar(
                  heading: r['label'],
                  summary: l.bill(r['status']),
                  primary: payment
                      ? FilledButton(
                          onPressed: () => c.open(ChargeAction.payment),
                          child: Text(l.actionLabel(ChargeAction.payment)),
                        )
                      : null,
                  menu: DeskCollectionMenu(
                    label: t('Autres actions', 'More actions'),
                    commands: {
                      for (final mode in ChargeAction.values.skip(1))
                        if (c.allowed(mode))
                          l.actionLabel(mode): () => c.open(mode),
                      if (c.mayIssue &&
                          c.invoice != InvoiceIssueState.requested)
                        t(
                          'Facture des frais en attente',
                          'Invoice all open charges',
                        ): c.invoice == InvoiceIssueState.creating
                            ? null
                            : () => c.issue(l.language),
                      t('Actualiser', 'Refresh'): c.refresh,
                    },
                  ),
                ),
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
                if (c.mayIssue && c.invoice == InvoiceIssueState.requested)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      t(
                        'Facture du compte demandée.',
                        'Account invoice requested.',
                      ),
                    ),
                  ),
                if (c.mayIssue && c.invoice == InvoiceIssueState.failed)
                  Text(
                    t(
                      'Demande non confirmée. Réessayez.',
                      'Request not confirmed. Try again.',
                    ),
                  ),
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
                  if (installments.isNotEmpty)
                    DeskCollectionToolbar(
                      heading: t('Échéances', 'Installments'),
                      summary: context.labels.resultCount(installments.length),
                    )
                  else
                    Text(
                      t('Échéance', 'Due date'),
                      style: context.type.titleMedium,
                    ),
                  if (installments.isEmpty) Text(l.date(r['dueDate'])),
                  for (final row in installments)
                    DeskGroup([
                      SizedBox(
                        width: Desk.facet,
                        child: Text(
                          row['label'],
                          style: context.type.titleSmall,
                        ),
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
                        label: Text(
                          t('Conditions acceptées', 'Accepted terms'),
                        ),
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
      ),
    );
  }
}
