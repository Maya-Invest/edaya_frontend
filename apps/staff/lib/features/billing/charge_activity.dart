import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'charge_activity_controller.dart';
import 'charge_controller.dart';
import 'entry_form.dart';
import 'payment_form.dart';

class ChargeActivity extends LScopedView<ChargeActivityController> {
  const ChargeActivity(this.tab, {super.key});
  final String tab;
  @override
  List<Object?> get args => [tab];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => ChargeActivityController(scope.find<ChargeController>(), tab),
    );
  }

  @override
  Widget buildView(BuildContext context, ChargeActivityController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    String show(int amount) =>
        c.owner.service.fees.currency.format(amount, l.language);
    return result(context, c, (data) {
      final items = c.payments ? data.entries : data.events;
      String event(Json row) => switch (row['kind']) {
        'assigned' => t('Frais attribués', 'Fee assigned'),
        'adjusted' => t('Ajustement', 'Charge adjusted'),
        'waived' => t('Remise', 'Charge waived'),
        'cancelled' => t('Annulation', 'Charge cancelled'),
        'allocated' => t('Paiement imputé', 'Payment applied'),
        'released' => t('Imputation annulée', 'Allocation reversed'),
        _ =>
          row['active'] == true
              ? t('Active', 'Active')
              : t('Annulée', 'Reversed'),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          DeskCollectionToolbar(
            summary:
                c.payments &&
                    (items.length > 1 || data.paid == 0) &&
                    items.isNotEmpty
                ? "${t('Total imputé', 'Total applied')} · ${show(data.paid)}"
                : l.resultCount(items.length),
          ),
          if (items.isEmpty)
            Text(
              c.payments
                  ? t('Aucune imputation.', 'No allocations yet.')
                  : t('Aucun historique.', 'No history yet.'),
            ),
          for (final row in items) ...[
            entryLine(
              context,
              event(row),
              row['amount'] == null ? '' : show(row['amount']),
              prominent: true,
            ),
            Text(
              [l.timestamp(row['at']), ?row['actor']].join(' · '),
              style: context.type.bodySmall,
            ),
            if (row['reason'] case final String reason) Text(reason),
            if (c.payments) ...[
              if (row['payment'] case final Json payment) ...[
                Text(
                  [
                    l.paymentMethod(payment['method']),
                    ?payment['reference'],
                  ].join(' · '),
                ),
                if (payment['kind'] == 'receipt' &&
                    payment['status'] == 'recorded')
                  DeskGroup([
                    if (c.stateFor(payment['id']) ==
                        InvoiceIssueState.requested)
                      Text(t('Reçu demandé.', 'Receipt requested.'))
                    else
                      TextButton.icon(
                        onPressed:
                            c.stateFor(payment['id']) ==
                                InvoiceIssueState.creating
                            ? null
                            : () => c.receipt(row, l.language),
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: Desk.icon,
                        ),
                        label: Text(t('Demander le reçu', 'Request receipt')),
                      ),
                    if (c.stateFor(payment['id']) == InvoiceIssueState.failed)
                      Text(
                        t(
                          'Demande non confirmée. Réessayez.',
                          'Request not confirmed. Try again.',
                        ),
                      ),
                  ]),
              ] else
                Text(t('Crédit du compte', 'Account credit')),
            ],
            const Divider(height: Desk.inset),
          ],
          if (!c.payments && items.any((r) => r['actor'] == null))
            Text(
              t(
                'Le nom de l’auteur est omis lorsqu’il n’a pas été enregistré.',
                'Staff names are shown when recorded.',
              ),
              style: context.type.bodySmall,
            ),
        ],
      );
    });
  }
}
