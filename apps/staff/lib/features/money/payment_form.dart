import 'dart:math';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/money.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import 'accounts.dart';

/// An amount typed in the school's currency, with shortcuts for the amounts
/// people are asked for most.
class MoneyEntry extends StatefulWidget {
  const MoneyEntry({
    super.key,
    required this.money,
    required this.value,
    required this.onChanged,
    this.shortcuts = const {},
    this.large = false,
    this.autofocus = false,
    this.label,
  });

  final FinanceAmount money;
  final String value;
  final ValueChanged<String> onChanged;

  /// Amounts in minor units by what they stand for.
  final Map<String, int> shortcuts;
  final bool large, autofocus;
  final String? label;

  @override
  State<MoneyEntry> createState() => _MoneyEntryState();
}

class _MoneyEntryState extends State<MoneyEntry> {
  late final _field = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(MoneyEntry before) {
    super.didUpdateWidget(before);
    if (widget.value != _field.text) _field.text = widget.value;
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang.code;
    final wrong = widget.value.trim().isNotEmpty && widget.money.parse(widget.value) == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: widget.label,
          child: TextField(
            controller: _field,
            autofocus: widget.autofocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.end,
            style: (widget.large ? context.type.headlineSmall : context.type.bodyMedium)!.copyWith(
              fontFeatures: tabular,
            ),
            onChanged: widget.onChanged,
            decoration: InputDecoration(
              isDense: !widget.large,
              suffixText: widget.money.currency,
              errorText: wrong ? context.t('Not an amount', 'Montant illisible') : null,
            ),
          ),
        ),
        if (widget.shortcuts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in widget.shortcuts.entries)
                  ActionChip(
                    label: Text('${e.key} · ${widget.money.format(e.value, lang)}'),
                    onPressed: () => widget.onChanged(widget.money.input(e.value)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A label with an amount at the end of the line.
class SumLine extends StatelessWidget {
  const SumLine(this.label, this.amount, {super.key, this.strong = false, this.alert = false});
  final String label, amount;
  final bool strong, alert;

  @override
  Widget build(BuildContext context) {
    final style = (strong ? context.type.titleSmall : context.type.bodyMedium)!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: Gap.md),
          Text(
            amount,
            style: style.copyWith(fontFeatures: tabular, color: alert ? context.ed.danger : null),
          ),
        ],
      ),
    );
  }
}

String? _amountCheck(FinanceAmount money, String value, Translate t, {int? limit, String? over}) {
  final amount = money.parse(value);
  if (amount == null || amount <= 0) {
    return t('Enter an amount above zero.', 'Saisissez un montant supérieur à zéro.');
  }
  return limit != null && amount > limit ? over : null;
}

List<FormItem> _paperwork(BuildContext context, Workspace work) {
  final t = context.t;
  return [
    PairItem(
      ChoiceItem(
        'method',
        t('How it was paid', 'Mode de paiement'),
        initial: 'cash',
        options: {for (final m in paymentMethods) m: methodName(m, t)},
      ),
      DateItem('date', t('Date', 'Date'), initial: schoolToday(work), last: schoolToday(work)),
    ),
    TextItem(
      'reference',
      t('Reference', 'Référence'),
      required: false,
      max: 200,
      help: t(
        'Cheque, transfer or mobile money number. Each one is used once a year.',
        'Numéro de chèque, de virement ou de mobile money. Chacun ne sert qu’une fois par an.',
      ),
    ),
    TextItem('notes', t('Note', 'Note'), required: false, max: 1000, lines: 2),
  ];
}

/// Records money received for one student and says where it goes.
class PaymentForm extends StatefulWidget {
  const PaymentForm(this.bench, this.account, {super.key, this.chargeId, required this.onRecorded});

  final Bench bench;
  final StudentAccount account;

  /// The bill this payment was opened from.
  final String? chargeId;
  final void Function(String paymentId) onRecorded;

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  String? _recorded;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang.code;
    final work = context.work;
    final account = widget.account;
    final money = schoolMoney(work);
    final from = account.debts.where((d) => d.id == widget.chargeId).firstOrNull;
    final mayApply =
        work.forStudent('PAYMENT_ALLOCATE', account.studentId, account.classId) &&
        account.debts.isNotEmpty;
    String show(int minor) => money.format(minor, lang);
    String mode(FormValues values) => mayApply ? values.s('mode') : 'account_only';
    Map<String, String> typed(FormValues values) =>
        Map<String, String>.from(values['parts'] as Map? ?? const {});
    Map<String, int> shares(FormValues values) =>
        shareOut(account, mode(values), money.parse(values.s('amount')) ?? 0, typed(values), money);

    return FormPanel.on(
      widget.bench,
      title: t('Record a payment', 'Encaisser un paiement'),
      subtitle: Text(account.name),
      submit: t('Record the payment', 'Enregistrer le paiement'),
      draft: 'payment:${account.studentId}:${widget.chargeId ?? ''}',
      done: t('Payment recorded.', 'Paiement enregistré.'),
      onDone: () => widget.onRecorded(_recorded!),
      items: [
        CustomItem(
          'amount',
          t('Amount received', 'Montant reçu'),
          initial: from == null ? '' : money.input(from.i('remaining')),
          check: (value) => _amountCheck(money, '$value', t),
          builder: (context, value, onChanged, _) => MoneyEntry(
            money: money,
            value: '$value',
            large: true,
            autofocus: true,
            label: t('Amount received', 'Montant reçu'),
            onChanged: onChanged,
            shortcuts: {
              if (from != null) t('This bill', 'Cette facture'): from.i('remaining'),
              if (account.late > 0 && account.late != account.due)
                t('All that is late', 'Tout le retard'): account.late,
              if (account.due > 0 && account.debts.length > 1 || from == null && account.due > 0)
                t('Everything due', 'Tout le reste dû'): account.due,
            },
          ),
        ),
        if (mayApply) ...[
          ChoiceItem(
            'mode',
            t('Use it for', 'Affecter à'),
            initial: from == null ? 'fifo' : 'targeted',
            options: {
              'fifo': t('Oldest bills first', 'Les plus anciennes'),
              'targeted': t('Bills I choose', 'Mon choix'),
              'account_only': t('Credit only', 'Crédit seul'),
            },
          ),
          CustomItem(
            'parts',
            t('Amount for each bill', 'Montant par facture'),
            when: (values) => values['mode'] == 'targeted',
            initial: <String, String>{if (from != null) from.id: money.input(from.i('remaining'))},
            check: (value) {
              final entered = Map<String, String>.from(value! as Map)
                ..removeWhere((_, v) => v.trim().isEmpty);
              if (entered.isEmpty) {
                return t(
                  'Enter an amount for at least one bill, or keep the money as credit.',
                  'Saisissez un montant pour au moins une facture, ou gardez la somme en crédit.',
                );
              }
              for (final bill in account.debts) {
                final raw = entered[bill.id];
                if (raw == null) continue;
                final amount = money.parse(raw);
                if (amount == null || amount <= 0 || amount > bill.i('remaining')) {
                  return t(
                    '“${bill.s('label')}” takes up to ${show(bill.i('remaining'))}.',
                    '« ${bill.s('label')} » accepte au plus ${show(bill.i('remaining'))}.',
                  );
                }
              }
              return null;
            },
            builder: (context, value, onChanged, values) {
              final parts = Map<String, String>.from(value! as Map);
              final funds = account.available + (money.parse(values.s('amount')) ?? 0);
              final used = shares(values).values.fold(0, (a, b) => a + b);
              return Column(
                children: [
                  for (final bill in account.debts)
                    _Part(
                      bill,
                      money: money,
                      value: parts[bill.id] ?? '',
                      room: max(0, funds - used),
                      onChanged: (text) => onChanged({...parts, bill.id: text}),
                    ),
                ],
              );
            },
          ),
        ] else
          NoteItem(
            account.debts.isEmpty
                ? t(
                    'Nothing is due, so this stays on the account as credit.',
                    'Rien n’est dû : la somme reste au crédit du compte.',
                  )
                : t(
                    'Your access does not include choosing bills. The money stays on the account as credit.',
                    'Vos droits ne permettent pas de choisir les factures. La somme reste au crédit du compte.',
                  ),
          ),
        ViewItem((context, values) {
          final received = money.parse(values.s('amount')) ?? 0;
          final used = shares(values);
          final after = account.available + received - used.values.fold<int>(0, (a, b) => a + b);
          return Surface(
            padding: const EdgeInsets.all(Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SumLine(t('Received', 'Reçu'), show(received)),
                if (account.available > 0)
                  SumLine(
                    t('Credit already on the account', 'Crédit déjà sur le compte'),
                    show(account.available),
                  ),
                for (final bill in account.debts)
                  if (used[bill.id] case final amount?)
                    SumLine(
                      amount == bill.i('remaining')
                          ? t('${bill.s('label')}, paid off', '${bill.s('label')}, soldée')
                          : t(
                              '${bill.s('label')}, ${show(bill.i('remaining') - amount)} left',
                              '${bill.s('label')}, reste ${show(bill.i('remaining') - amount)}',
                            ),
                      '− ${show(amount)}',
                    ),
                const Divider(height: Gap.lg),
                SumLine(
                  t('Credit after this payment', 'Crédit après ce paiement'),
                  show(after),
                  strong: true,
                  alert: after < 0,
                ),
                if (after < 0)
                  Text(
                    t(
                      'The bills take more than there is. Lower an amount.',
                      'Les factures dépassent la somme disponible. Réduisez un montant.',
                    ),
                    style: context.type.bodySmall!.copyWith(color: context.ed.danger),
                  ),
              ],
            ),
          );
        }),
        ..._paperwork(context, work),
      ],
      onSubmit: (values) async {
        final received = money.parse(values.s('amount'))!;
        final used = shares(values);
        if (account.available + received < used.values.fold<int>(0, (a, b) => a + b)) {
          throw Refusal(
            t(
              'The bills take more than there is. Lower an amount.',
              'Les factures dépassent la somme disponible. Réduisez un montant.',
            ),
          );
        }
        final id = values.s(PanelForm.identity);
        final chosen = mode(values);
        await sendPayment(context.session, work, 'record-payment', {
          'id': id,
          if (account.accountId case final at?)
            'accountId': at
          else ...{
            'studentId': account.studentId,
            'academicYearId': work.yearId,
          },
          'amount': received,
          'paymentDate': values.s('date'),
          'method': values.s('method'),
          'reference': ?values.opt('reference'),
          'notes': ?values.opt('notes'),
          'allocation': {
            'mode': chosen,
            if (chosen == 'targeted')
              'targets': [
                for (final e in used.entries) {'chargeId': e.key, 'amount': e.value},
              ],
          },
        });
        _recorded = id;
      },
    );
  }
}

class _Part extends StatelessWidget {
  const _Part(
    this.bill, {
    required this.money,
    required this.value,
    required this.room,
    required this.onChanged,
  });
  final Json bill;
  final FinanceAmount money;
  final String value;

  /// What is still free to use.
  final int room;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final left = bill.i('remaining');
    final fill = min(left, room);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TwoLine(
              bill.s('label'),
              [
                t(
                  '${money.format(left, lang.code)} left',
                  'reste ${money.format(left, lang.code)}',
                ),
                if (bill.opt('dueDate') != null)
                  t(
                    'due ${lang.date(bill.day('dueDate'))}',
                    'le ${lang.date(bill.day('dueDate'))}',
                  ),
              ].join(' · '),
            ),
          ),
          const SizedBox(width: Gap.sm),
          if (value.trim().isEmpty && fill > 0)
            TextButton(
              onPressed: () => onChanged(money.input(fill)),
              child: Text(
                fill == left ? t('Pay in full', 'Solder') : t('Use the rest', 'Mettre le reste'),
              ),
            ),
          SizedBox(
            width: 150,
            child: MoneyEntry(
              money: money,
              value: value,
              label: t('Amount for ${bill.s('label')}', 'Montant pour ${bill.s('label')}'),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gives credit back to a family.
class RefundForm extends StatefulWidget {
  const RefundForm(this.bench, this.account, {super.key, required this.onRecorded});
  final Bench bench;

  /// One of [creditAccounts].
  final Json account;
  final void Function(String paymentId) onRecorded;

  @override
  State<RefundForm> createState() => _RefundFormState();
}

class _RefundFormState extends State<RefundForm> {
  String? _recorded;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang.code;
    final work = context.work;
    final money = schoolMoney(work);
    final available = widget.account.i('available');
    return FormPanel.on(
      widget.bench,
      title: t('Give credit back', 'Rembourser un crédit'),
      subtitle: Text(widget.account.s('studentName')),
      submit: t('Record the refund', 'Enregistrer le remboursement'),
      draft: 'refund:${widget.account.s('studentId')}',
      done: t('Refund recorded.', 'Remboursement enregistré.'),
      onDone: () => widget.onRecorded(_recorded!),
      items: [
        NoteItem(
          t(
            'Record money you hand back to the family. Bills already paid stay paid. If a payment was entered by mistake, reverse that payment instead.',
            'Enregistrez l’argent que vous rendez à la famille. Les factures déjà réglées le restent. Si un paiement a été saisi par erreur, annulez plutôt ce paiement.',
          ),
        ),
        CustomItem(
          'amount',
          t('Amount given back', 'Montant rendu'),
          initial: money.input(available),
          check: (value) => _amountCheck(
            money,
            '$value',
            t,
            limit: available,
            over: t(
              'The account holds ${money.format(available, lang)}.',
              'Le compte dispose de ${money.format(available, lang)}.',
            ),
          ),
          builder: (context, value, onChanged, _) => MoneyEntry(
            money: money,
            value: '$value',
            large: true,
            autofocus: true,
            label: t('Amount given back', 'Montant rendu'),
            onChanged: onChanged,
            shortcuts: {t('All the credit', 'Tout le crédit'): available},
          ),
        ),
        ViewItem(
          (context, values) => SumLine(
            t('Credit left after', 'Crédit restant'),
            money.format(available - (money.parse(values.s('amount')) ?? 0), lang),
            strong: true,
            alert: (money.parse(values.s('amount')) ?? 0) > available,
          ),
        ),
        ..._paperwork(context, work),
      ],
      onSubmit: (values) async {
        final id = values.s(PanelForm.identity);
        await sendPayment(context.session, work, 'refund-available-balance', {
          'id': id,
          'accountId': widget.account.s('accountId'),
          'amount': money.parse(values.s('amount')),
          'paymentDate': values.s('date'),
          'method': values.s('method'),
          'reference': ?values.opt('reference'),
          'notes': ?values.opt('notes'),
        });
        _recorded = id;
      },
    );
  }
}

/// The first step of a payment started from the list: who it is for.
class ChoosePayer extends StatelessWidget {
  const ChoosePayer(this.bench, {super.key});
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return Inspector(
      title: t('Record a payment', 'Encaisser un paiement'),
      subtitle: Text(t('Which student is it for?', 'Pour quel élève ?')),
      onClose: bench.endAction,
      scroll: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: !work.can('STUDENT_READ')
            ? Notice(
                t(
                  'Open the bill first, then record its payment there.',
                  'Ouvrez d’abord la facture, puis encaissez-la depuis sa fiche.',
                ),
              )
            : PickList(
                search: (text) async => findStudents(
                  work,
                  text,
                  classes: await classNames(context.book),
                  where: (row) => work.forStudent('PAYMENT_RECORD', row.id, row.opt('classId')),
                ),
                onPick: (student) => bench.create(on: student.id),
              ),
      ),
    );
  }
}

/// The first step of a refund: accounts that hold credit.
class ChooseCredit extends StatelessWidget {
  const ChooseCredit(this.bench, {super.key});
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final money = schoolMoney(context.work);
    return Inspector(
      title: t('Give credit back', 'Rembourser un crédit'),
      subtitle: Text(t('Accounts with credit', 'Comptes créditeurs')),
      onClose: bench.endAction,
      child: Reads<List<Json>>(
        topics: const ['money'],
        load: () => creditAccounts(context.work),
        builder: (context, accounts) => accounts.isEmpty
            ? EmptyState(
                icon: Icons.savings_outlined,
                title: t('No account holds credit', 'Aucun compte créditeur'),
                detail: t(
                  'A refund gives back money that no bill uses.',
                  'Un remboursement rend de l’argent qu’aucune facture n’utilise.',
                ),
              )
            : Column(
                children: [
                  for (final row in accounts)
                    PanelLink(
                      icon: Icons.account_balance_wallet_outlined,
                      label: row.s('studentName'),
                      detail: money.format(row.i('available'), context.lang.code),
                      onTap: () => bench.act('refund', on: row.s('studentId')),
                    ),
                ],
              ),
      ),
    );
  }
}
