import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';

import '../../app/guardian_words.dart';
import '../../app/money.dart';
import '../../app/when.dart';
import '../../design/components/components.dart';
import 'models/fee_formatting.dart';
import 'models/student_charge_line.dart';

const _figures = [FontFeature.tabularFigures()];

/// One fee line, whatever it was read from.
typedef Charge = ({
  String id,
  String label,
  DateTime? due,
  int expected,
  int paid,
  int left,
  String currency,
  ChargeStatus status,
});

typedef Receipt = ({
  String id,
  String fee,
  DateTime date,
  int amount,
  String currency,
  String method,
  String kind,
});

bool chargeSettled(Charge charge) =>
    charge.left <= 0 ||
    const {
      ChargeStatus.paid,
      ChargeStatus.cancelled,
      ChargeStatus.waived,
    }.contains(charge.status);

double chargeShare(Charge charge) => charge.expected <= 0
    ? 0
    : (charge.paid / charge.expected).clamp(0, 1).toDouble();

MobileTone chargeTone(ChargeStatus status) => switch (status) {
  ChargeStatus.overdue => MobileTone.error,
  ChargeStatus.paid => MobileTone.success,
  ChargeStatus.partial => MobileTone.warning,
  _ => MobileTone.neutral,
};

/// When a line is due, in the words of someone who has to pay it.
String dueText(BuildContext context, DateTime? due, DateTime now) {
  if (due == null) return words(context, 'Sans échéance', 'No due date');
  final away = daysUntil(due, now);
  final date = dayText(context, due);
  if (away < 0) return words(context, 'Attendu le $date', 'Was due $date');
  return away <= 7
      ? words(
          context,
          'À payer $date · ${distanceText(context, due, now)}',
          'Due $date · ${distanceText(context, due, now)}',
        )
      : words(context, 'À payer le $date', 'Due $date');
}

/// A line still to pay: what is left, by when, and how far it already is.
class ChargeRow extends StatelessWidget {
  const ChargeRow({
    super.key,
    required this.charge,
    required this.now,
    required this.onTap,
  });

  final Charge charge;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final settled = chargeSettled(charge);
    final started = charge.paid > 0;
    return MobileRow(
      title: charge.label,
      subtitle: settled ? null : dueText(context, charge.due, now),
      trailing: AmountText(
        moneyText(
          context,
          settled ? charge.expected : charge.left,
          charge.currency,
        ),
        quiet: settled,
      ),
      below: settled
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                if (started) ...[
                  MobileBar(value: chargeShare(charge)),
                  Text(
                    words(
                      context,
                      '${moneyText(context, charge.paid, charge.currency)} déjà payés',
                      '${moneyText(context, charge.paid, charge.currency)} already paid',
                    ),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: MobileText.detail,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (charge.status == ChargeStatus.overdue)
                  MobileStatus(
                    tone: MobileTone.error,
                    label: formatChargeStatus(context.tr, charge.status),
                  ),
              ],
            ),
      onTap: onTap,
    );
  }
}

class AmountText extends StatelessWidget {
  const AmountText(this.amount, {super.key, this.quiet = false});

  final String amount;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      amount,
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: MobileText.row,
        fontFeatures: _figures,
        color: quiet ? theme.colorScheme.onSurfaceVariant : null,
      ),
    );
  }
}

class ReceiptRow extends StatelessWidget {
  const ReceiptRow({super.key, required this.receipt, required this.onTap});

  final Receipt receipt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final back = receipt.kind == 'disbursement';
    return MobileRow(
      icon: back ? Icons.undo : Icons.receipt_long_outlined,
      iconColor: back ? null : MobileColors.of(context).ok,
      title: receipt.fee.isEmpty
          ? formatPaymentKind(context.tr, receipt.kind)
          : receipt.fee,
      subtitle: [
        if (back) formatPaymentKind(context.tr, receipt.kind),
        dayText(context, receipt.date),
        formatPaymentMethod(context.tr, receipt.method),
      ].join(' · '),
      trailing: AmountText(
        moneyText(context, receipt.amount, receipt.currency),
      ),
      onTap: onTap,
    );
  }
}

/// A label and its figure on one line of a statement.
class FeeFact extends StatelessWidget {
  const FeeFact(this.label, this.value, {super.key, this.strong = false});

  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style:
                (strong
                        ? theme.textTheme.titleMedium
                        : theme.textTheme.bodyLarge)
                    ?.copyWith(
                      fontSize: MobileText.row,
                      fontFeatures: _figures,
                    ),
          ),
        ],
      ),
    );
  }
}

/// The headline of a sheet about money.
class FeeHeadline extends StatelessWidget {
  const FeeHeadline({
    super.key,
    required this.over,
    required this.amount,
    this.under,
    this.status,
  });

  final String over, amount;
  final String? under;
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(over, style: quiet),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            amount,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: MobileText.figure,
              fontFeatures: _figures,
            ),
          ),
        ),
        if (under != null) Text(under!, style: quiet),
        if (status != null) ...[const SizedBox(height: 8), status!],
        const SizedBox(height: 16),
      ],
    );
  }
}
