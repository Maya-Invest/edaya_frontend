import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/billing/billing_labels.dart';
import 'package:edaya_staff/features/billing/charge_controller.dart'
    show InvoiceIssueState;
import 'package:edaya_staff/features/billing/entry_form.dart' show entryLine;
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../profile/student_profile_controller.dart';
import 'student_finances_controller.dart';

class StudentFinances extends LScopedView<StudentFinancesController> {
  const StudentFinances({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => StudentFinancesController(scope.find<StudentProfileController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StudentFinancesController controller) {
    final c = controller, l = context.labels, t = context.t;
    String amount(int minor) => c.money.formatNumber(minor, l.language);
    String movement(AccountMovement row) => switch (row.kind) {
      'payment_receipt' => t('Paiement reçu', 'Payment received'),
      'payment_reversal' => t('Paiement extourné', 'Payment reversed'),
      'refund' => t('Remboursement', 'Refund'),
      'allocation_settle' => t('Paiement imputé', 'Payment applied'),
      'allocation_reverse' => t('Imputation annulée', 'Allocation reversed'),
      _ => row.signedAmount > 0 ? t('Crédit', 'Credit') : t('Débit', 'Debit'),
    };
    Widget document(String key) {
      final label = switch (key) {
        'account-statement.v1' => t('Relevé', 'Statement'),
        'invoice.v1' => t('Facture', 'Invoice'),
        _ => t('Relance', 'Reminder'),
      };
      final state = c.stateFor(key);
      if (state == InvoiceIssueState.requested) {
        return Text(
          '$label · ${t("Demande envoyée", "Requested")}',
          style: context.type.labelMedium,
        );
      }
      return OutlinedButton.icon(
        onPressed: state == InvoiceIssueState.creating
            ? null
            : () => c.issue(key, l.language),
        label: Text(
          state == InvoiceIssueState.failed
              ? '$label · ${t("Réessayer", "Try again")}'
              : label,
        ),
        icon: const Icon(Icons.description_outlined, size: Desk.icon),
      );
    }

    return result(context, c, (d) {
      final fees = d.charges;
      final single = fees.length == 1 ? fees.first : null;
      final templates = c.options.toList();
      final summary = t('Solde du compte', 'Account balance');
      final activity = t('Mouvements', 'Account activity');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.group,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.related,
            children: [
              DeskGroup([
                Text(
                  '$summary · ${c.money.currency}',
                  style: context.type.titleMedium,
                ),
                IconButton(
                  tooltip: t('Actualiser', 'Refresh'),
                  onPressed: c.refresh,
                  icon: const Icon(Icons.refresh, size: Desk.icon),
                ),
              ]),
              entryLine(
                context,
                t('Crédit disponible', 'Available credit'),
                amount(d.available),
              ),
              entryLine(
                context,
                l.bill('outstanding'),
                amount(d.outstanding),
                prominent: true,
              ),
              if (single != null)
                Text(
                  '${single.label} · ${l.bill(single.status)}',
                  style: context.type.bodySmall,
                ),
              entryLine(
                context,
                t('Dont en retard', 'Of which overdue'),
                amount(d.overdue),
              ),
            ],
          ),
          if (templates.isNotEmpty)
            DeskGroup([
              Text(
                t('Demander un PDF', 'Request PDF'),
                style: context.type.labelMedium,
              ),
              for (final key in templates) document(key),
            ]),
          if (fees.isEmpty)
            Text(t('Aucun frais attribué.', 'No assigned fees.')),
          if (fees.length > 1)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.related,
              children: [
                Text(
                  '${t("Frais", "Fees")} · ${fees.length}',
                  style: context.type.titleMedium,
                ),
                for (final fee in fees) ...[
                  const Divider(height: 1),
                  entryLine(
                    context,
                    '${fee.label} · ${l.bill(fee.status)}',
                    amount(fee.due),
                  ),
                ],
              ],
            ),
          if (d.movements.isEmpty)
            Text(t('Aucun mouvement sur le compte.', 'No account activity.'))
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.related,
              children: [
                Text(
                  '$activity · ${c.money.currency}',
                  style: context.type.titleMedium,
                ),
                for (final row in d.movements) ...[
                  const Divider(height: 1),
                  entryLine(
                    context,
                    movement(row),
                    '${row.signedAmount > 0 ? "+" : ""}${amount(row.signedAmount)}',
                    prominent: true,
                  ),
                  entryLine(
                    context,
                    SchoolDates.displayDate(row.date, l.language),
                    '${l.bill("remaining")} ${amount(row.balance)}',
                  ),
                ],
              ],
            ),
        ],
      );
    });
  }
}
