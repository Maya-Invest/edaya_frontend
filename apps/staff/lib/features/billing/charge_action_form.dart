import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/fees/fee.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'charge_action_controller.dart';
import 'charge_controller.dart';
import 'entry_form.dart';

extension ChargeLabels on StaffLabels {
  String actionLabel(ChargeAction action) => switch (action) {
    ChargeAction.payment => t('Enregistrer un paiement', 'Record payment'),
    ChargeAction.allocate => t('Imputer le crédit', 'Apply credit'),
    ChargeAction.adjust => t('Ajuster le montant', 'Adjust charge'),
    ChargeAction.waive => t('Accorder une remise', 'Waive charge'),
    ChargeAction.cancel => t('Annuler les frais', 'Cancel charge'),
    ChargeAction.unallocate => t('Libérer le crédit', 'Unapply credit'),
  };
}

class ChargeActionForm extends LScopedView<ChargeActionController> {
  const ChargeActionForm(this.mode, {super.key});
  final ChargeAction mode;
  @override
  List<Object?> get args => [mode];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ChargeActionController>(
      () => ChargeActionController(
        scope.find<ChargeController>(),
        mode,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, ChargeActionController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final charge = c.charge.charge;
    final waive = mode == ChargeAction.waive;
    final cancel = mode == ChargeAction.cancel;
    final unit = c.money.currency;
    String show(int value) => c.money.format(value, l.language);
    return entryForm(
      context,
      c,
      title: l.actionLabel(mode),
      destructive: cancel,
      summary: [charge['studentName'], charge['label']].join(' · '),
      submit: switch (mode) {
        ChargeAction.adjust => t(
          'Confirmer l’ajustement',
          'Confirm adjustment',
        ),
        ChargeAction.waive => t('Confirmer la remise', 'Confirm waiver'),
        ChargeAction.cancel => t(
          'Confirmer l’annulation',
          'Confirm cancellation',
        ),
        _ => t('Confirmer', 'Confirm'),
      },
      fields: (items) => [
        if (c.releasing) ...[
          Text(
            t(
              'Le montant sélectionné sera recrédité sur le compte. Le paiement restera enregistré.',
              'The selected amount will return to the account as credit. The payment will stay on record.',
            ),
          ),
          if (items.isEmpty)
            Text(t('Aucune imputation active.', 'No active allocations.'))
          else if (items.length == 1)
            entryLine(
              context,
              SchoolDates.displayDate(
                Fee.day(items.first['recordedAt']),
                l.language,
              ),
              show(items.first['amount']),
              prominent: true,
            )
          else
            entrySelect(c, 'selection', t('Imputation', 'Allocation'), {
              for (final (index, row) in items.indexed)
                row['id']:
                    '${index + 1}. ${SchoolDates.displayDate(Fee.day(row["recordedAt"]), l.language)} · ${show(row["amount"])}',
            }, selection: c.selected?['id']),
        ] else ...[
          entryLine(
            context,
            t('Solde dû', 'Balance due'),
            show(c.charge.due),
            prominent: true,
          ),
          if (c.applying) ...[
            entryLine(
              context,
              t('Crédit disponible', 'Available credit'),
              show(c.charge.balance),
            ),
            entrySelect(c, 'allocation', t('Imputation', 'Apply credit'), {
              'targeted': t('Ces frais uniquement', 'This invoice only'),
              'fifo': t('Échéances les plus anciennes', 'Earliest due first'),
            }),
          ],
          if (c.needsAmount)
            entryField(
              c,
              'amount',
              t('Montant ($unit)', 'Amount ($unit)'),
              focus: true,
              amount: true,
              error: c.validAmount || c.value('amount').isEmpty
                  ? null
                  : t(
                      'Saisissez un montant positif de ${show(c.limit)} au maximum.',
                      'Enter a positive amount up to ${show(c.limit)}.',
                    ),
              hint: waive
                  ? t(
                      'Laissez vide pour exonérer tout le solde.',
                      'Leave blank to waive the full balance.',
                    )
                  : null,
            ),
          if (c.needsReason) ...[
            if (cancel)
              Text(
                t(
                  'Ces frais ne seront plus dus.',
                  'This charge will no longer be due.',
                ),
              ),
            entryField(
              c,
              'reason',
              t('Motif', 'Reason'),
              long: true,
              focus: cancel,
            ),
            if (!cancel && c.validAmount)
              entryLine(
                context,
                t('Nouveau solde', 'New balance'),
                show(c.charge.due - (c.amount ?? c.charge.due)),
                prominent: true,
              ),
          ],
          if (c.checking) const LinearProgressIndicator(),
          if (c.failed)
            DeskGroup([
              Text(
                t(
                  'Vérification du solde impossible.',
                  'Could not verify available credit.',
                ),
              ),
              OutlinedButton(
                onPressed: c.check,
                child: Text(t('Réessayer', 'Retry')),
              ),
            ]),
          if (c.preview case final preview?)
            DeskPanel(
              children: [
                Text(
                  t('Aperçu de l’imputation', 'Allocation preview'),
                  style: context.type.titleMedium,
                ),
                if (rows(preview['allocations']).isEmpty)
                  Text(t('Aucun frais à régler.', 'No open invoices.')),
                for (final line in rows(preview['allocations']))
                  entryLine(context, line['label'], show(-line['amount'])),
                entryLine(
                  context,
                  t('Crédit restant', 'Remaining credit'),
                  show(preview['availableAfter']),
                  prominent: true,
                ),
              ],
            ),
        ],
      ],
    );
  }
}
