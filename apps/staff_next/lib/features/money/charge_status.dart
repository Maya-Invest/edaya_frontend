import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/widgets.dart';

import '../../core/scope.dart';

const chargeStatuses = ['pending', 'partial', 'paid', 'overdue', 'waived', 'cancelled'];

String chargeStatusName(String? status, String Function(String, String) t) => switch (status) {
  'pending' => t('To pay', 'À payer'),
  'partial' => t('Partly paid', 'En partie'),
  'paid' => t('Paid', 'Payée'),
  'overdue' => t('Late', 'En retard'),
  'waived' => t('Waived', 'Exonérée'),
  'cancelled' => t('Cancelled', 'Annulée'),
  _ => status ?? '—',
};

/// The state of a bill. The server names one state, so a bill that is both
/// partly paid and late says both here.
class ChargeStatus extends StatelessWidget {
  const ChargeStatus(this.status, {super.key, this.late = false});
  ChargeStatus.of(Json row, {super.key}) : status = row.opt('status'), late = row.i('overdue') > 0;
  final String? status;
  final bool late;

  @override
  Widget build(BuildContext context) => StatusPill(
    late && status == 'partial'
        ? context.t('Partly paid, late', 'Payée en partie, en retard')
        : chargeStatusName(late && status == 'pending' ? 'overdue' : status, context.t),
    tone: switch (status) {
      'pending' || 'partial' when late => Tone.danger,
      'paid' => Tone.ok,
      'overdue' => Tone.danger,
      'partial' => Tone.warn,
      'pending' => Tone.info,
      _ => Tone.neutral,
    },
  );
}

String movementName(Json row, String Function(String, String) t) => switch (row['sourceKind']) {
  'payment_receipt' => t('Payment received', 'Paiement reçu'),
  'payment_reversal' => t('Payment reversed', 'Paiement annulé'),
  'refund' => t('Refund', 'Remboursement'),
  'allocation_settle' => t('Used to pay a bill', 'Affecté à une facture'),
  'allocation_reverse' => t('Taken back from a bill', 'Retiré d’une facture'),
  _ => row['direction'] == 'credit' ? t('Credit', 'Crédit') : t('Debit', 'Débit'),
};
