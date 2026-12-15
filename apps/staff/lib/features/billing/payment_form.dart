import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'entry_form.dart';
import 'payment_controller.dart';

extension MethodLabel on StaffLabels {
  String paymentMethod(String method) => switch (method) {
    'cash' => t('Espèces', 'Cash'),
    'card' => t('Carte', 'Card'),
    'bank_transfer' => t('Virement', 'Bank transfer'),
    'mobile_money' => t('Mobile Money', 'Mobile money'),
    'other' => t('Autre', 'Other'),
    _ => method,
  };
}

class PaymentForm extends LScopedView<PaymentController> {
  const PaymentForm(
    this.student, {
    required this.visible,
    required this.cancel,
    required this.saved,
    this.chargeId,
    this.refund = false,
    super.key,
  });
  final Json student;
  final String? chargeId;
  final bool refund;
  final bool Function() visible;
  final VoidCallback cancel, saved;
  @override
  List<Object?> get args => [student['studentId'], chargeId, refund];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => PaymentController(
        scope.find<AppShellController>(),
        confirmDiscard,
        cancel,
        saved,
        student,
        visible,
        chargeId: chargeId,
        refund: refund,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, PaymentController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final unit = c.money.currency;
    String show(int value) => c.money.format(value, l.language);
    return entryForm(
      context,
      c,
      title: refund
          ? t('Remboursement', 'Refund')
          : t('Nouveau paiement', 'New payment'),
      summary: student['studentName'],
      submit: refund
          ? t('Confirmer le remboursement', 'Confirm refund')
          : t('Enregistrer le paiement', 'Record payment'),
      fields: (data) => [
        DeskGroup([
          SizedBox(
            width: Desk.facet,
            child: entryField(
              c,
              'amount',
              t('Montant ($unit)', 'Amount ($unit)'),
              focus: true,
              amount: true,
              error: c.validAmount || c.value('amount').isEmpty
                  ? null
                  : t('Montant invalide.', 'Invalid amount.'),
            ),
          ),
          SizedBox(
            width: Desk.facet,
            child: entryField(
              c,
              'date',
              t('Date', 'Date'),
              error: c.validDate
                  ? null
                  : t('Utilisez AAAA-MM-JJ.', 'Use YYYY-MM-DD.'),
            ),
          ),
          SizedBox(
            width: Desk.facet,
            child: entrySelect(c, 'method', t('Mode de paiement', 'Method'), {
              for (final method in paymentMethods)
                method: l.paymentMethod(method),
            }),
          ),
        ]),
        if (c.mayApply && c.debts.isNotEmpty) ...[
          entrySelect(c, 'mode', t('Imputation', 'Apply payment'), {
            'targeted': t('Frais choisis', 'Selected invoices'),
            'fifo': t('Échéances les plus anciennes', 'Earliest due first'),
            'account_only': t(
              'Créditer le compte uniquement',
              'Account credit only',
            ),
          }),
          if (c.mode == 'targeted')
            for (final row in c.debts) _Target(row),
        ] else if (!refund)
          Text(
            t(
              'La somme sera créditée sur le compte, sans imputation.',
              'The payment will stay on the account as credit.',
            ),
          ),
        DeskPanel(
          children: [
            if (c.available > 0)
              entryLine(
                context,
                t('Crédit disponible', 'Available credit'),
                show(c.available),
              ),
            if (c.mode == 'fifo')
              for (final line in c.lines)
                entryLine(context, line['label'], show(-line['amount'])),
            entryLine(
              context,
              t('Crédit après opération', 'Resulting credit'),
              show(c.credit),
              prominent: true,
            ),
            if (c.credit < 0)
              Text(
                t(
                  'Le montant dépasse les fonds disponibles.',
                  'The amount exceeds the available funds.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
          ],
        ),
        entryField(
          c,
          'reference',
          t('Référence (facultatif)', 'Reference (optional)'),
        ),
        entryField(
          c,
          'notes',
          t('Notes (facultatif)', 'Notes (optional)'),
          long: true,
        ),
      ],
    );
  }
}

class _Target extends LView<PaymentController> {
  const _Target(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, PaymentController controller) {
    final c = controller;
    final t = context.t;
    final selected = c.selected(row['id']);
    final due = c.money.format(row['remaining'], context.labels.language);
    return DeskGroup([
      SizedBox(
        width: Desk.search,
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: selected,
          onChanged: c.locked ? null : (_) => c.toggle(row),
          title: Text(row['label']),
          subtitle: Text(t('Reste $due', 'Due $due')),
        ),
      ),
      if (selected)
        SizedBox(
          width: Desk.facet,
          child: entryField(
            c,
            'target-${row["id"]}',
            t('Imputé (${c.money.currency})', 'Applied (${c.money.currency})'),
            amount: true,
            error: c.targetValid(row)
                ? null
                : t(
                    'De 1 unité au solde dû.',
                    'Enter a positive amount up to the balance.',
                  ),
          ),
        ),
    ]);
  }
}
