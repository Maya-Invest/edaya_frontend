import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/book.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../incidents/incidents.dart' show ClassFilter;
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import '../tools/import_button.dart';
import 'balance_check.dart';
import '../shared/peeks.dart';
import 'accounts.dart';
import 'charge_forms.dart';
import 'charge_status.dart';
import 'fee_assign.dart';
import 'fee_words.dart';
import 'reminders.dart';

/// What the billing list asks the server for.
Json chargeQuery(ListQuery query) => {
  'search': query.text.isEmpty ? null : query.text,
  'due': query['due'] == 'all' ? null : query['due'],
  'status': query['status'],
  'feeId': query['fee'],
  'classGroupId': query['class'],
  'studentId': query['student'],
  'dueFrom': query['dueFrom'],
  'dueTo': query['dueTo'],
}..removeWhere((_, value) => value == null);

/// The bills of the year, starting with the ones still to be paid.
class BillingPage extends StatelessWidget {
  const BillingPage({super.key});

  static Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    if (work.yearId == null) return const ListPage([], total: 0);
    final book = context.book;
    final page = await work.client.runQuery('get-finance-billing-page', {
      ...work.financeScope,
      ...chargeQuery(query),
      'sort': query.sort ?? 'dueDate',
      'direction': query.descending ? 'desc' : 'asc',
      'offset': query.offset,
      'limit': pageSize,
    });
    final classes = await classNames(book);
    final rows = [
      for (final row in page.list('rows')) {...row, 'className': classes[row['classId']]},
    ];
    return ListPage(
      rows,
      offset: query.offset,
      total: page.i('total'),
      more: rows.isNotEmpty && query.offset + rows.length < page.i('total'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final money = schoolMoney(work);
    Widget sum(int minor, {bool strong = false}) => Text(
      minor == 0 ? '—' : money.formatNumber(minor, lang.code),
      style: (strong ? context.type.titleSmall : context.type.bodyMedium)!.copyWith(
        fontFeatures: tabular,
      ),
    );
    return ListBench(
      base: '/finance/billing',
      title: t('Billing', 'Facturation'),
      byPath: true,
      panelWidth: 560,
      topics: const ['money'],
      defaults: const {'due': 'outstanding'},
      load: (query) => _load(context, query),
      search: t('Student or fee', 'Élève ou frais'),
      labelOf: (row) => '${row.s('studentName')}, ${row.s('label')}',
      emptyIcon: Icons.task_alt,
      emptyTitle: work.yearId == null
          ? t('Open a school year first', 'Ouvrez d’abord une année scolaire')
          : t('Nothing left to pay', 'Rien ne reste à payer'),
      emptyDetail: t(
        'Every bill of this year is settled, or none exists yet.',
        'Toutes les factures de l’année sont réglées, ou aucune n’existe encore.',
      ),
      emptyAction: (context, bench) => OutlinedButton(
        onPressed: () => bench.setFilter({'due': 'all'}),
        child: Text(t('Show all bills', 'Voir toutes les factures')),
      ),
      actions: (context, bench, page) => [
        if (checksMoney(work))
          TextButton(
            onPressed: () => context.nav.open('/finance/checks'),
            child: Text(t('Check balances', 'Vérifier les soldes')),
          ),
        const ImportButton(ImportKind.billing),
        if (page != null && page.items.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => bench.act('remind'),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: Text(t('Reminders', 'Rappels')),
          ),
        if (work.can('PAYMENT_RECORD'))
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Bill a fee', 'Facturer des frais')),
          ),
      ],
      filters: (context, bench) => [
        Segmented<String>(
          label: t('Show', 'Afficher'),
          value: bench.filter('due'),
          options: {
            'outstanding': t('To pay', 'À payer'),
            'overdue': t('Late', 'En retard'),
            'all': t('All', 'Toutes'),
          },
          onChanged: (value) => bench.setFilter({'due': value, 'status': null}),
        ),
        _FeeFilter(bench),
        ClassFilter(bench),
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('status'),
          options: {for (final s in chargeStatuses) s: chargeStatusName(s, t)},
          onChanged: (value) => bench.setFilter({'status': value, if (value != null) 'due': 'all'}),
        ),
        PeriodFilter(
          from: bench.filterOrNull('dueFrom'),
          to: bench.filterOrNull('dueTo'),
          onChanged: (from, to) => bench.setFilter({'dueFrom': from, 'dueTo': to}),
        ),
        if (bench.filterOrNull('student') != null) _OneStudent(bench),
      ],
      intro: (context, bench, _) => work.yearId == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BalanceAlert(),
                _Totals(bench, key: ValueKey(bench.filterOrNull('fee'))),
              ],
            ),
      columns: [
        Col(
          label: t('Student', 'Élève'),
          flex: 3,
          sort: 'student',
          cell: (_, row) => TwoLine(row.s('studentName'), row.opt('className')),
        ),
        Col(
          label: t('Fee', 'Frais'),
          flex: 3,
          from: 560,
          sort: 'label',
          cell: (_, row) => Cell(row.s('label')),
        ),
        Col(
          label: t('Due', 'Échéance'),
          width: 116,
          from: 720,
          sort: 'dueDate',
          cell: (_, row) => Cell(row.opt('dueDate') == null ? '—' : lang.date(row.day('dueDate'))),
        ),
        Col(
          label: t('Billed (${money.currency})', 'Facturé (${money.currency})'),
          width: 120,
          from: 920,
          end: true,
          sort: 'net',
          cell: (_, row) => sum(row.i('netAmount')),
        ),
        Col(
          label: t('Left', 'Reste'),
          width: 112,
          end: true,
          sort: 'remaining',
          cell: (_, row) => sum(row.i('remaining'), strong: true),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 132,
          from: 460,
          sort: 'status',
          cell: (_, row) => ChargeStatus.of(row),
        ),
      ],
      csvName: 'billing',
      csv: [
        (t('Student', 'Élève'), (r) => r['studentName']),
        (t('Class', 'Classe'), (r) => r['className']),
        (t('Fee', 'Frais'), (r) => r['label']),
        (t('Billed', 'Facturé'), (r) => money.input(r.i('netAmount'))),
        (t('Paid', 'Payé'), (r) => money.input(r.i('allocatedAmount'))),
        (t('Left', 'Reste'), (r) => money.input(r.i('remaining'))),
        (t('Currency', 'Devise'), (r) => r['currency']),
        (t('Due', 'Échéance'), (r) => r.day('dueDate')),
        (t('Status', 'Statut'), (r) => chargeStatusName(r.opt('status'), t)),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return switch (bench.action) {
            'new' when work.can('PAYMENT_RECORD') => AssignFee(bench),
            'remind' => Reminders(bench),
            _ => null,
          };
        }
        return Reads<ChargeFile>(
          key: ValueKey(id),
          topics: const ['money'],
          load: () => ChargeFile.load(work, context.book, id),
          waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
          failed: (context, error, retry) => ReadFailure(bench, error, retry),
          builder: (context, file) =>
              chargeForm(context, bench, file.charge) ?? _Charge(bench, file),
        );
      },
    );
  }
}

/// The student a link narrowed the list to.
class _OneStudent extends StatelessWidget {
  const _OneStudent(this.bench);
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final name = bench.page().lastValue?.items.firstOrNull?.opt('studentName');
    return InputChip(
      label: Text(name ?? context.t('One student', 'Un élève')),
      onDeleted: () => bench.setFilter({'student': null}),
      deleteButtonTooltipMessage: context.t('Show every student', 'Voir tous les élèves'),
    );
  }
}

class _FeeFilter extends StatelessWidget {
  const _FeeFilter(this.bench);
  final Bench bench;

  @override
  Widget build(BuildContext context) => Reads<List<Json>>(
    topics: const ['fees'],
    load: () => loadFees(context.work),
    waiting: const SizedBox.shrink(),
    failed: (_, _, _) => const SizedBox.shrink(),
    builder: (context, fees) => fees.isEmpty
        ? const SizedBox.shrink()
        : ChoiceFilter<String>(
            label: context.t('Fee', 'Frais'),
            value: bench.filterOrNull('fee'),
            options: {for (final fee in fees) fee.id: fee.s('name')},
            onChanged: (value) => bench.setFilter({'fee': value}),
          ),
  );
}

/// The year's money at a glance, for all fees or for the one being filtered.
class _Totals extends StatelessWidget {
  const _Totals(this.bench, {super.key});
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final fee = bench.filterOrNull('fee');
    return Reads<Json>(
      topics: const ['money'],
      load: () => context.work.client.runQuery(
        fee == null ? 'get-finance-overview' : 'get-fee-finance-overview',
        {...context.work.financeScope, 'feeId': ?fee},
      ),
      waiting: const SizedBox(height: 62),
      // The list still stands without its totals.
      failed: (_, _, _) => const SizedBox.shrink(),
      builder: (context, sums) => MoneyStrip(
        note: fee == null
            ? t('All bills of the year', 'Toutes les factures de l’année')
            : t('This fee, whole year', 'Ces frais, toute l’année'),
        billed: sums.i('netBilled'),
        paid: sums.i('applied'),
        left: sums.i('outstanding'),
        late: sums.i('overdue'),
        lateStudents: sums.i('overdueStudents'),
        onLate: () => bench.setFilter({'due': 'overdue', 'status': null}),
      ),
    );
  }
}

/// Billed, paid and left on one line, with the share already paid.
class MoneyStrip extends StatelessWidget {
  const MoneyStrip({
    this.flat = false,
    super.key,
    required this.billed,
    required this.paid,
    required this.left,
    required this.late,
    this.lateStudents,
    this.note,
    this.onLate,
  });

  final int billed, paid, left, late;
  final int? lateStudents;

  /// Inside a card, which already gives it a frame.
  final bool flat;
  final String? note;
  final VoidCallback? onLate;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = context.ed;
    Widget figure(String label, String value, {Color? color}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.type.labelSmall),
        Text(
          value,
          style: context.type.titleMedium!.copyWith(fontFeatures: tabular, color: color),
        ),
      ],
    );
    final lateFigure = figure(
      lateStudents == null || late == 0
          ? t('Late', 'En retard')
          : t(
              'Late, ${lateStudents!} ${lateStudents == 1 ? 'student' : 'students'}',
              'En retard, ${lateStudents!} élève${lateStudents! > 1 ? 's' : ''}',
            ),
      context.money(late),
      color: late > 0 ? c.danger : null,
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 32,
          runSpacing: Gap.sm,
          children: [
            figure(t('Billed', 'Facturé'), context.money(billed)),
            figure(t('Paid', 'Payé'), context.money(paid)),
            figure(t('Left to pay', 'Reste à payer'), context.money(left)),
            if (onLate == null || late == 0)
              lateFigure
            else
              Tooltip(
                message: t('Show the late bills', 'Voir les factures en retard'),
                child: InkWell(onTap: onLate, child: lateFigure),
              ),
          ],
        ),
        const SizedBox(height: Gap.sm),
        PaidBar(paid: paid, billed: billed),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(note!, style: context.type.labelSmall),
          ),
      ],
    );
    return flat
        ? body
        : Surface(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: body);
  }
}

/// The share of a bill, a fee or a year that is paid.
class PaidBar extends StatelessWidget {
  const PaidBar({super.key, required this.paid, required this.billed});
  final int paid, billed;

  @override
  Widget build(BuildContext context) {
    final share = billed <= 0 ? 0.0 : (paid / billed).clamp(0.0, 1.0);
    final percent = (share * 100).round();
    return Semantics(
      label: context.t('$percent% paid', '$percent % payé'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          height: 6,
          child: LinearProgressIndicator(
            value: share,
            backgroundColor: context.ed.fill,
            color: context.ed.ok,
          ),
        ),
      ),
    );
  }
}

/// Everything about one bill.
class ChargeFile {
  const ChargeFile(this.charge, this.agreement, this.history, this.names);
  final Json charge, history;
  final Json? agreement;
  final Map<String, String> names;

  static Future<ChargeFile> load(Workspace work, Book book, String id) async {
    final answer = await work.client.requestRoute<Object?>(
      'POST',
      '/core/queries/get-finance-billing-detail',
      body: {...work.financeScope, 'chargeId': id},
    );
    if (answer is! Map) throw ApiError(404, null);
    final charge = Json.from(answer);
    final account = charge.opt('accountId');
    final (agreement, history, names, classes) = await (
      _agreement(work, charge),
      account == null ? Future.value(const <String, dynamic>{}) : accountHistory(work, account),
      colleagues(work, [
        for (final key in const ['adjustedById', 'waivedById', 'cancelledById']) charge.opt(key),
      ]),
      classNames(book),
    ).wait;
    return ChargeFile(
      {...charge, 'className': classes[charge['classId']]},
      agreement,
      history,
      names,
    );
  }

  static Future<Json?> _agreement(Workspace work, Json charge) async {
    try {
      return await work.client.getEntityByPublicName(
        'student-service-enrollments',
        charge.s('enrollmentId'),
      );
    } catch (_) {
      return null;
    }
  }
}

class _Charge extends StatelessWidget {
  const _Charge(this.bench, this.file);
  final Bench bench;
  final ChargeFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final charge = file.charge;
    final left = charge.i('remaining');
    final credit = charge.i('availableCredit');
    final parts = settledInstallments(charge);
    final payments = {for (final p in file.history.list('payments')) p.id: p};
    final active = activeAllocations(file.history, chargeId: charge.id)
      ..sort((a, b) => b.s('recordedAt').compareTo(a.s('recordedAt')));
    bool allows(ChargeAction action) => chargeAllows(work, charge, action);
    final more = [
      for (final action in ChargeAction.values.skip(1))
        if (allows(action)) action,
    ];
    final reductions = [
      (
        'adjusted',
        t('Lowered', 'Baissée'),
        charge.i('adjustmentAmount'),
        charge.opt('adjustmentReason'),
      ),
      ('waived', t('Waived', 'Exonérée'), charge.i('waiverAmount'), charge.opt('waiverReason')),
      ('cancelled', t('Cancelled', 'Annulée'), null, charge.opt('cancellationReason')),
    ].where((r) => charge['${r.$1}At'] != null).toList();
    final account =
        charge.opt('accountId') ??
        'sya:${work.schoolId}:${charge.s('studentId')}:${work.yearId}:${charge.s('currency')}';

    return Inspector(
      cards: true,
      title: charge.s('label'),
      subtitle: Text(
        charge.opt('dueDate') == null
            ? t('No due date', 'Sans échéance')
            : t(
                'Due ${lang.date(charge.day('dueDate'))}',
                'Échéance ${lang.date(charge.day('dueDate'))}',
              ),
      ),
      status: [ChargeStatus.of(charge)],
      onClose: bench.close,
      actions: [
        if (allows(ChargeAction.pay))
          FilledButton(
            onPressed: () => bench.act('pay'),
            child: Text(
              hasPendingPayment(work, charge.s('studentId'))
                  ? t('Check payment', 'Vérifier le paiement')
                  : t('Record a payment', 'Encaisser'),
            ),
          ),
        if (more.isNotEmpty)
          Popover(
            width: 280,
            anchor: (context, toggle, _) =>
                OutlinedButton(onPressed: toggle, child: Text(t('More', 'Plus'))),
            content: (_, close) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final action in more)
                  PopoverOption(
                    label: chargeActionName(action, t),
                    onTap: () {
                      close();
                      bench.act(action.name);
                    },
                  ),
              ],
            ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('Student', 'Élève'),
            children: [
              PersonLink(
                {'id': charge.s('studentId'), 'name': charge.s('studentName')},
                kind: 'student',
                detail: charge.opt('className'),
                trailing: TextButton(
                  onPressed: () =>
                      bench.setFilter({'student': charge.s('studentId'), 'due': 'all'}),
                  child: Text(t('All their bills', 'Toutes ses factures')),
                ),
              ),
            ],
          ),
          SectionCard(
            t('Amounts', 'Montants'),
            children: [
              MoneyStrip(
                flat: true,
                billed: charge.i('netAmount'),
                paid: charge.i('allocatedAmount'),
                left: left,
                late: charge.i('overdue'),
              ),
            ],
          ),
          if (credit > 0 && left > 0) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'The account holds ${context.money(credit)} of credit.',
                  'Le compte dispose de ${context.money(credit)} de crédit.',
                ),
                action: allows(ChargeAction.credit)
                    ? TextButton(
                        onPressed: () => bench.act('credit'),
                        child: Text(t('Use it', 'L’utiliser')),
                      )
                    : null,
              ),
            ),
          ],
          if (parts.length > 1)
            SectionCard(
              t('Instalments', 'Échéancier'),
              children: [
                Ruled(gap: 0, [
                  for (final part in parts)
                    _Line(
                      part.s('label'),
                      [
                        if (part.opt('dueDate') != null) lang.date(part.day('dueDate')),
                        if (part['status'] == 'partial')
                          t(
                            '${context.money(part.i('paid'))} paid',
                            '${context.money(part.i('paid'))} payés',
                          ),
                      ].join(' · '),
                      context.money(part.i('expectedAmount')),
                      trailing: ChargeStatus(part.opt('status')),
                    ),
                ]),
                if (reductions.isNotEmpty)
                  Text(
                    t(
                      'Instalments show amounts before any reduction.',
                      'L’échéancier indique les montants avant réduction.',
                    ),
                    style: context.type.bodySmall,
                  ),
              ],
            ),
          SectionCard(
            t('What paid it', 'Règlements'),
            children: [
              if (active.isEmpty)
                Text(t('Nothing yet.', 'Aucun règlement.'), style: context.type.bodySmall)
              else
                Ruled(gap: 2, [
                  for (final row in active)
                    _Settlement(
                      row,
                      payments[row['causedByPaymentId']],
                      onTakeBack: allows(ChargeAction.release)
                          ? () => bench.act('release', on: row.id)
                          : null,
                    ),
                ]),
            ],
          ),
          if (reductions.isNotEmpty)
            SectionCard(
              t('Changes to the bill', 'Modifications de la facture'),
              children: [
                Ruled(gap: 0, [
                  for (final (key, label, amount, reason) in reductions)
                    _Line(
                      label,
                      [
                        lang.dateTime(schoolTime(work, charge.opt('${key}At'))),
                        ?file.names[charge['${key}ById']],
                        ?reason,
                      ].join(' · '),
                      amount == null || amount == 0 ? '' : '− ${context.money(amount)}',
                    ),
                ]),
              ],
            ),
          _Trail(charge, file.history),
          if (file.agreement case final agreement?) _Agreement(agreement),
          SectionCard(
            t('PDFs of the account', 'PDF du compte'),
            children: [
              if (left > 0)
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final template in [
                      'invoice.v1',
                      if (charge.i('overdue') > 0) 'payment-reminder.v1',
                    ])
                      AsyncButton(
                        label: documentName(template, t),
                        icon: Icons.picture_as_pdf_outlined,
                        onPressed: () => requestDocument(
                          context,
                          template: template,
                          source: account,
                          studentId: charge.s('studentId'),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: Gap.sm),
              Text(
                t(
                  'An invoice lists everything the student still owes, not only this bill.',
                  'La facture reprend tout ce que l’élève doit encore, pas seulement cette ligne.',
                ),
                style: context.type.bodySmall,
              ),
              IssuedDocuments(
                where: {'studentId': charge.s('studentId'), 'academicYearId': work.yearId},
                only: (row) => row['sourceId'] == account,
                name: charge.s('studentName'),
                empty: '',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.title, this.detail, this.amount, {this.trailing});
  final String title, detail, amount;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: TwoLine(title, detail.isEmpty ? null : detail)),
        const SizedBox(width: Gap.md),
        Text(amount, style: context.type.titleSmall!.copyWith(fontFeatures: tabular)),
        if (trailing != null) ...[const SizedBox(width: Gap.md), trailing!],
      ],
    ),
  );
}

class _Settlement extends StatelessWidget {
  const _Settlement(this.row, this.payment, {this.onTakeBack});
  final Json row;
  final Json? payment;
  final VoidCallback? onTakeBack;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final paid = payment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line(
          paid == null
              ? t('Credit of the account', 'Crédit du compte')
              : methodName(paid.opt('method'), t),
          paid == null
              ? lang.dateTime(schoolTime(work, row.opt('recordedAt')))
              : [lang.date(paid.day('paymentDate')), ?paid.opt('reference')].join(' · '),
          context.money(row.i('amount')),
        ),
        Wrap(
          spacing: Gap.xs,
          children: [
            if (paid != null)
              TextButton(
                onPressed: () =>
                    context.nav.open('/finance/payment/${Uri.encodeComponent(paid.id)}'),
                child: Text(t('Payment and receipt', 'Paiement et reçu')),
              ),
            if (onTakeBack != null)
              TextButton(onPressed: onTakeBack, child: Text(t('Take it back', 'Le retirer'))),
          ],
        ),
      ],
    );
  }
}

/// Every movement on the bill, oldest money included, folded away because it
/// answers a dispute rather than the daily question.
class _Trail extends StatelessWidget {
  const _Trail(this.charge, this.history);
  final Json charge, history;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final events = <(String at, String label, int? amount)>[
      if (charge.opt('createdAt') case final at?)
        (at, t('Billed', 'Facturée'), charge.i('expectedAmount')),
      for (final (key, field, label) in [
        ('adjusted', 'adjustmentAmount', t('Lowered', 'Baissée')),
        ('waived', 'waiverAmount', t('Waived', 'Exonérée')),
      ])
        if (charge.opt('${key}At') case final at?) (at, label, charge.i(field)),
      if (charge.opt('cancelledAt') case final at?) (at, t('Cancelled', 'Annulée'), null),
      for (final row in history.list('allocations'))
        if (row['chargeId'] == charge.id)
          (
            row.s('recordedAt'),
            row['kind'] == 'settle'
                ? t('Money put on it', 'Somme affectée')
                : t('Money taken back', 'Somme retirée'),
            row.i('amount'),
          ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    if (events.length < 2) return const SizedBox.shrink();
    return _Fold(
      title: t('Full history', 'Historique complet'),
      child: Column(
        children: [
          Ruled(gap: 0, [
            for (final (at, label, amount) in events)
              _Line(
                label,
                lang.dateTime(schoolTime(work, at)),
                amount == null ? '' : context.money(amount),
              ),
          ]),
        ],
      ),
    );
  }
}

/// What the family agreed to when the fee was billed.
class _Agreement extends StatelessWidget {
  const _Agreement(this.agreement);
  final Json agreement;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final terms = agreement.obj('acceptedTerms');
    if (terms.isEmpty) return const SizedBox.shrink();
    final single = terms.obj('billingTerms').opt('singleDueDate');
    return _Fold(
      title: t('Terms when it was billed', 'Conditions au moment de la facturation'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Facts([
            (t('Billed on', 'Facturée le'), lang.date(agreement.day('enrolledAt'))),
            (
              t('How', 'Origine'),
              agreement['source'] == 'automatic'
                  ? t('Automatic billing', 'Facturation automatique')
                  : t('By a colleague', 'Par un collègue'),
            ),
            (t('Fee', 'Frais'), terms.s('name')),
            (t('Price', 'Tarif'), context.money(terms.i('price'))),
            if (single != null) (t('Due', 'Échéance'), lang.date(single.split('T').first)),
          ]),
          for (final part in terms.list('installmentTemplates'))
            _Line(
              part.s('label'),
              part.opt('dueDate') == null ? '' : lang.date(part.day('dueDate')),
              '${lang.number(part.n('percentage') ?? 0)} %',
            ),
        ],
      ),
    );
  }
}

class _Fold extends StatelessWidget {
  const _Fold({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.md),
    child: Surface(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: Gap.md),
        shape: const Border(),
        title: Text(title, style: context.type.titleSmall),
        children: [child],
      ),
    ),
  );
}
