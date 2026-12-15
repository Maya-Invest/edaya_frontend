part of 'ledger_page.dart';

class _Payee extends LScopedView<PayeeController> {
  const _Payee(this.mode, {super.key});
  final LedgerAction mode;
  @override
  List<Object?> get args => [mode];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => PayeeController(scope.find<LedgerController>(), mode));
  }

  @override
  Widget buildView(BuildContext context, PayeeController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final selection = c.selection;
    final list = c.list;
    final money = list.service.fees.currency;
    if (selection != null) {
      return PaymentForm(
        selection,
        key: ValueKey(c.id),
        visible: () => c.visible,
        refund: c.refund,
        cancel: c.back,
        saved: list.saved,
      );
    }
    return SingleChildScrollView(
      child: DeskPage(
        reading: true,
        title: c.refund ? t('Rembourser un solde', 'Refund credit') : l.record,
        primary: TextButton(
          onPressed: list.close,
          child: Text(t('Retour', 'Back')),
        ),
        body: result(context, c, (items) {
          final matches = c.matches;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.related,
            children: [
              if (c.id.isNotEmpty)
                Text(t('Élève indisponible.', 'Student unavailable.')),
              if (c.refund)
                Text(
                  t(
                    'Le remboursement retire des fonds disponibles sans annuler les imputations.',
                    'A refund pays out available credit and leaves applied payments in place.',
                  ),
                ),
              DeskCollectionToolbar(
                search: DeskSearchField(
                  field: c.search,
                  label: t('Choisir un élève', 'Choose a student'),
                  onChanged: c.type,
                  submit: c.type,
                ),
                summary: l.resultCount(matches.length),
              ),
              if (matches.isEmpty)
                Text(
                  c.refund
                      ? t(
                          'Aucun crédit remboursable.',
                          'No refundable credit found.',
                        )
                      : t('Aucun élève.', 'No students found.'),
                ),
              for (final row in matches.take(c.limit)) ...[
                InkWell(
                  onTap: () => c.choose(row),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Desk.related),
                    child: DeskGroup([
                      Text(row['studentName'], style: context.type.titleSmall),
                      if (list.classes[row['classId']] case final label?)
                        Text(label),
                      if (row['identifier'] case final String code) Text(code),
                      if (c.refund)
                        Text(money.format(row['availableCredit'], l.language)),
                    ]),
                  ),
                ),
                const Divider(height: 1),
              ],
              if (matches.length > c.limit)
                TextButton(
                  onPressed: c.more,
                  child: Text(t('Afficher la suite', 'Show more')),
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _Reverse extends LScopedView<ReverseController> {
  const _Reverse(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () =>
          ReverseController(scope.find<LedgerController>(), id, confirmDiscard),
    );
  }

  @override
  Widget buildView(BuildContext context, ReverseController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    String show(int value) => c.money.format(value, l.language);
    return entryForm(
      context,
      c,
      title: l.reverse,
      summary: c.data?.payment['studentName'] ?? '',
      submit: t('Confirmer l’extourne', 'Confirm reversal'),
      destructive: true,
      fields: (data) => [
        entryLine(
          context,
          [
            l.day(data.payment['paymentDate']),
            l.paymentMethod(data.payment['method']),
            ?data.payment['reference'],
          ].join(' · '),
          show(data.payment['amount']),
          prominent: true,
        ),
        entryLine(
          context,
          t('Crédit disponible', 'Available credit'),
          show(data.available),
        ),
        if (c.mayRelease)
          CheckboxListTile(
            value: c.release,
            onChanged: c.locked
                ? null
                : (v) => c.change('release', v == true ? 'yes' : 'no'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              t(
                'Annuler aussi les imputations liées à ce paiement (${show(c.applied)})',
                'Also release credit applied from this receipt (${show(c.applied)})',
              ),
            ),
          ),
        if (c.after < 0)
          Text(
            t(
              'Crédit insuffisant. Libérez les imputations avant l’extourne.',
              'Insufficient credit. Unapply the allocations before reversing the payment.',
            ),
            style: TextStyle(color: context.colors.error),
          )
        else
          entryLine(
            context,
            t('Crédit après extourne', 'Credit after reversal'),
            show(c.after),
            prominent: true,
          ),
      ],
    );
  }
}
