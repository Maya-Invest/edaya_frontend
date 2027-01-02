import 'dart:math';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'accounts.dart';
import 'payment_form.dart';

/// What can be done to a bill, by the name each action has in the address.
enum ChargeAction { pay, credit, release, adjust, waive, cancel }

/// Whether the person may do it and the bill allows it.
bool chargeAllows(Workspace work, Json charge, ChargeAction action) {
  bool can(String permission) => moneyRight(work, permission, charge);
  final open = charge['status'] != 'cancelled' && charge.i('remaining') > 0;
  return switch (action) {
    ChargeAction.pay =>
      can('PAYMENT_RECORD') && (open || hasPendingPayment(work, charge.s('studentId'))),
    ChargeAction.credit => open && can('PAYMENT_ALLOCATE') && charge.i('availableCredit') > 0,
    ChargeAction.release => can('PAYMENT_ALLOCATE') && charge.i('allocatedAmount') > 0,
    ChargeAction.adjust => open && can('PAYMENT_RECORD') && charge['adjustedAt'] == null,
    ChargeAction.waive => open && can('PAYMENT_RECORD') && charge['waivedAt'] == null,
    ChargeAction.cancel =>
      can('PAYMENT_RECORD') &&
          can('PAYMENT_CANCEL') &&
          charge['status'] != 'cancelled' &&
          charge.i('allocatedAmount') == 0,
  };
}

String chargeActionName(ChargeAction action, Translate t) => switch (action) {
  ChargeAction.pay => t('Record a payment', 'Encaisser un paiement'),
  ChargeAction.credit => t('Use the account’s credit', 'Utiliser le crédit du compte'),
  ChargeAction.release => t('Take a payment back from it', 'Retirer un paiement affecté'),
  ChargeAction.adjust => t('Lower the amount', 'Baisser le montant'),
  ChargeAction.waive => t('Grant a waiver', 'Accorder une exonération'),
  ChargeAction.cancel => t('Cancel this bill', 'Annuler cette facture'),
};

const _touches = ['money', 'documents'];

Widget? chargeForm(BuildContext context, Bench bench, Json charge) {
  final work = context.work;
  final action = ChargeAction.values.where((a) => a.name == bench.action).firstOrNull;
  if (action == null || !chargeAllows(work, charge, action)) return null;
  return switch (action) {
    ChargeAction.pay => FormRead<StudentAccount>(
      bench,
      load: () => StudentAccount.load(
        work,
        charge.s('studentId'),
        name: charge.opt('studentName'),
        classId: charge.opt('classId'),
      ),
      builder: (context, account) =>
          PaymentForm(bench, account, chargeId: charge.id, onRecorded: (_) => bench.endAction()),
    ),
    ChargeAction.credit => _UseCredit(bench, charge),
    ChargeAction.release => FormRead<Json>(
      bench,
      load: () => accountHistory(work, charge.s('accountId')),
      builder: (context, history) => _Release(bench, charge, history),
    ),
    ChargeAction.adjust ||
    ChargeAction.waive => _Reduce(bench, charge, waive: action == ChargeAction.waive),
    ChargeAction.cancel => _Cancel(bench, charge),
  };
}

Widget _about(Json charge) => Text([charge.s('studentName'), charge.s('label')].join(' · '));

class _UseCredit extends StatelessWidget {
  const _UseCredit(this.bench, this.charge);
  final Bench bench;
  final Json charge;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang.code;
    final work = context.work;
    final money = schoolMoney(work);
    final credit = charge.i('availableCredit');
    final limit = min(credit, charge.i('remaining'));
    Json? plan(FormValues values) {
      if (values['mode'] == 'fifo') return {'mode': 'fifo'};
      final amount = money.parse(values.s('amount'));
      if (amount == null || amount <= 0 || amount > limit) return null;
      return {
        'mode': 'targeted',
        'targets': [
          {'chargeId': charge.id, 'amount': amount},
        ],
      };
    }

    return FormPanel.on(
      bench,
      title: t('Use the account’s credit', 'Utiliser le crédit du compte'),
      subtitle: _about(charge),
      submit: t('Use the credit', 'Utiliser le crédit'),
      done: t('Credit used.', 'Crédit utilisé.'),
      items: [
        ViewItem(
          (context, _) => SumLine(
            t('Credit on the account', 'Crédit du compte'),
            money.format(credit, lang),
            strong: true,
          ),
        ),
        ChoiceItem(
          'mode',
          t('Use it for', 'Affecter à'),
          initial: 'targeted',
          options: {
            'targeted': t('This bill only', 'Cette facture'),
            'fifo': t('Oldest bills first', 'Les plus anciennes'),
          },
        ),
        CustomItem(
          'amount',
          t('Amount', 'Montant'),
          initial: money.input(limit),
          when: (values) => values['mode'] == 'targeted',
          check: (value) {
            final amount = money.parse('$value');
            return amount == null || amount <= 0 || amount > limit
                ? t(
                    'Enter an amount up to ${money.format(limit, lang)}.',
                    'Saisissez au plus ${money.format(limit, lang)}.',
                  )
                : null;
          },
          builder: (context, value, onChanged, _) => MoneyEntry(
            money: money,
            value: '$value',
            label: t('Amount', 'Montant'),
            onChanged: onChanged,
          ),
        ),
        ViewItem((context, values) {
          final wanted = plan(values);
          return wanted == null
              ? const SizedBox.shrink()
              : _Preview(charge.s('accountId'), wanted, key: ValueKey('$wanted'));
        }),
      ],
      onSubmit: (values) => context.session.run('allocate-account-balance', {
        'id': values.s(PanelForm.identity),
        'accountId': charge.s('accountId'),
        'allocation': plan(values),
      }, touches: _touches),
    );
  }
}

/// What the server would do with the credit.
class _Preview extends StatelessWidget {
  const _Preview(this.accountId, this.plan, {super.key});
  final String accountId;
  final Json plan;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Reads<Json>(
      load: () async {
        final client = context.work.client;
        // Typing an amount replaces this widget, so only the last one asks.
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!context.mounted) throw const Stopped();
        return client.runQuery('preview-account-allocation', {
          'accountId': accountId,
          'allocation': plan,
        });
      },
      builder: (context, preview) => Surface(
        padding: const EdgeInsets.all(Gap.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (preview.list('allocations').isEmpty)
              Text(t('No bill to pay.', 'Aucune facture à régler.')),
            for (final line in preview.list('allocations'))
              SumLine(line.s('label'), '− ${context.money(line.i('amount'))}'),
            const Divider(height: Gap.lg),
            SumLine(
              t('Credit left', 'Crédit restant'),
              context.money(preview.i('availableAfter')),
              strong: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _Release extends StatelessWidget {
  const _Release(this.bench, this.charge, this.history);
  final Bench bench;
  final Json charge, history;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final payments = {for (final p in history.list('payments')) p.id: p};
    final active = activeAllocations(history, chargeId: charge.id);
    String name(Json row) {
      final payment = payments[row['causedByPaymentId']];
      return [
        context.money(row.i('amount')),
        payment == null
            ? t('from the credit', 'depuis le crédit')
            : '${methodName(payment.opt('method'), t)} ${lang.date(payment.day('paymentDate'))}',
      ].join(' · ');
    }

    final wanted = active.where((r) => r.id == bench.subject).firstOrNull;
    return FormPanel.on(
      bench,
      title: t('Take a payment back from this bill', 'Retirer un paiement de cette facture'),
      subtitle: _about(charge),
      submit: t('Take it back', 'Retirer'),
      done: t('Back on the account as credit.', 'Somme remise au crédit du compte.'),
      items: [
        NoteItem(
          t(
            'The amount returns to the account as credit and this bill is owed again. The payment itself stays recorded.',
            'La somme revient au crédit du compte et la facture redevient due. Le paiement reste enregistré.',
          ),
        ),
        if (active.isEmpty)
          NoteItem(
            t('Nothing pays this bill any more.', 'Plus rien ne règle cette facture.'),
            tone: Tone.warn,
          )
        else
          PickItem.of(
            'allocation',
            t('Which one', 'Lequel'),
            initial: wanted?.id ?? active.first.id,
            options: [for (final row in active) Pick(row.id, name(row))],
          ),
      ],
      onSubmit: (values) async {
        final id = values.opt('allocation');
        if (id == null) throw const Stopped();
        await context.session.run('reverse-allocation', {'allocationId': id}, touches: _touches);
      },
    );
  }
}

class _Reduce extends StatelessWidget {
  const _Reduce(this.bench, this.charge, {required this.waive});
  final Bench bench;
  final Json charge;
  final bool waive;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang.code;
    final money = schoolMoney(context.work);
    final due = charge.i('remaining');
    return FormPanel.on(
      bench,
      title: chargeActionName(waive ? ChargeAction.waive : ChargeAction.adjust, t),
      subtitle: _about(charge),
      submit: waive ? t('Grant the waiver', 'Accorder') : t('Lower the amount', 'Baisser'),
      done: waive
          ? t('Waiver granted.', 'Exonération accordée.')
          : t('Amount lowered.', 'Montant baissé.'),
      items: [
        NoteItem(
          waive
              ? t(
                  'For a scholarship or a hardship case. A bill can be waived once.',
                  'Pour une bourse ou une situation difficile. Une facture ne peut être exonérée qu’une fois.',
                )
              : t(
                  'For a price billed too high. A bill can be lowered once.',
                  'Pour un montant facturé trop élevé. Une facture ne peut être baissée qu’une fois.',
                ),
        ),
        CustomItem(
          'amount',
          waive ? t('Amount waived', 'Montant exonéré') : t('Lower by', 'Baisser de'),
          initial: waive ? money.input(due) : '',
          check: (value) {
            final amount = money.parse('$value');
            return amount == null || amount <= 0 || amount > due
                ? t(
                    'Enter an amount up to ${money.format(due, lang)}.',
                    'Saisissez au plus ${money.format(due, lang)}.',
                  )
                : null;
          },
          builder: (context, value, onChanged, _) => MoneyEntry(
            money: money,
            value: '$value',
            autofocus: true,
            label: t('Amount', 'Montant'),
            onChanged: onChanged,
            shortcuts: {if (waive) t('All that is left', 'Tout le reste'): due},
          ),
        ),
        ViewItem((context, values) {
          final amount = money.parse(values.s('amount')) ?? 0;
          return Column(
            children: [
              SumLine(t('Left to pay now', 'Reste à payer actuel'), money.format(due, lang)),
              SumLine(
                t('Left to pay after', 'Reste à payer ensuite'),
                money.format(due - amount, lang),
                strong: true,
                alert: amount > due,
              ),
            ],
          );
        }),
        TextItem.reason(t('Reason', 'Motif')),
      ],
      onSubmit: (values) {
        final amount = money.parse(values.s('amount'));
        return context.session.run(waive ? 'waive-student-charge' : 'adjust-student-charge', {
          'chargeId': charge.id,
          'reason': values.s('reason'),
          (waive ? 'waiverAmount' : 'adjustmentAmount'): amount,
        }, touches: _touches);
      },
    );
  }
}

class _Cancel extends StatelessWidget {
  const _Cancel(this.bench, this.charge);
  final Bench bench;
  final Json charge;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return FormPanel.on(
      bench,
      title: chargeActionName(ChargeAction.cancel, t),
      subtitle: _about(charge),
      submit: t('Cancel the bill', 'Annuler la facture'),
      danger: true,
      done: t('Bill cancelled.', 'Facture annulée.'),
      items: [
        NoteItem(
          t(
            '${context.money(charge.i('remaining'))} will no longer be due. The bill stays visible as cancelled and cannot be reopened.',
            '${context.money(charge.i('remaining'))} ne seront plus dus. La facture reste visible comme annulée et ne peut pas être rouverte.',
          ),
          tone: Tone.warn,
        ),
        TextItem.reason(t('Reason', 'Motif')),
      ],
      onSubmit: (values) => context.session.run('cancel-student-charge', {
        'chargeId': charge.id,
        'reason': values.s('reason'),
      }, touches: _touches),
    );
  }
}
