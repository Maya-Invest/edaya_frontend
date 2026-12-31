import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/book.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../incidents/incidents.dart' show ClassFilter;
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import '../tools/import_button.dart';
import '../shared/peeks.dart';
import 'accounts.dart';
import 'payment_form.dart';

/// Money that came in and money given back, the latest first.
class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key});

  static Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    if (work.yearId == null) return const ListPage([], total: 0);
    final book = context.book;
    final page = await work.client.runQuery('get-finance-payments-page', {
      ...work.financeScope,
      if (query.text.isNotEmpty) 'search': query.text,
      'classGroupId': ?query['class'],
      'status': ?query['status'],
      'studentId': ?query['student'],
      'sort': query.sort ?? 'paymentDate',
      'direction': query.sort != null && !query.descending ? 'asc' : 'desc',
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
    return ListBench(
      base: '/finance/payment',
      title: t('Payments', 'Paiements'),
      byPath: true,
      panelWidth: 560,
      topics: const ['money'],
      load: (query) => _load(context, query),
      search: t('Student or reference', 'Élève ou référence'),
      labelOf: (row) => '${row.s('studentName')}, ${context.money(row.i('amount'))}',
      emptyIcon: Icons.payments_outlined,
      emptyTitle: work.yearId == null
          ? t('Open a school year first', 'Ouvrez d’abord une année scolaire')
          : t('No payment this year', 'Aucun paiement cette année'),
      actions: (context, bench, _) => [
        const ImportButton(ImportKind.payments),
        if (work.can('PAYMENT_REVERSE'))
          OutlinedButton(
            onPressed: () => bench.act('refund'),
            child: Text(t('Give credit back', 'Rembourser')),
          ),
        if (work.can('PAYMENT_RECORD'))
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Record a payment', 'Encaisser un paiement')),
          ),
      ],
      filters: (context, bench) => [
        ClassFilter(bench),
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('status'),
          options: {'recorded': t('Valid', 'Valides'), 'reversed': t('Reversed', 'Annulés')},
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
      ],
      columns: [
        Col(
          label: t('Student', 'Élève'),
          flex: 3,
          sort: 'student',
          cell: (_, row) => TwoLine(row.s('studentName'), row.opt('className')),
        ),
        Col(
          label: t('Date', 'Date'),
          width: 116,
          from: 480,
          sort: 'paymentDate',
          cell: (_, row) => Cell(lang.date(row.day('paymentDate'))),
        ),
        Col(
          label: t('How', 'Mode'),
          flex: 2,
          from: 640,
          cell: (_, row) => TwoLine(methodName(row.opt('method'), t), row.opt('reference')),
        ),
        Col(
          label: t('Amount', 'Montant'),
          width: 150,
          end: true,
          sort: 'amount',
          cell: (context, row) => _Amount(row),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 124,
          from: 560,
          sort: 'status',
          cell: (_, row) => PaymentStatus(row),
        ),
      ],
      csvName: 'payments',
      csv: [
        (t('Date', 'Date'), (r) => r.day('paymentDate')),
        (t('Student', 'Élève'), (r) => r['studentName']),
        (t('Class', 'Classe'), (r) => r['className']),
        (
          t('Kind', 'Nature'),
          (r) => r['kind'] == 'receipt' ? t('Payment', 'Paiement') : t('Refund', 'Remboursement'),
        ),
        (t('How', 'Mode'), (r) => methodName(r.opt('method'), t)),
        (t('Reference', 'Référence'), (r) => r['reference']),
        (t('Amount', 'Montant'), (r) => money.input(r.i('amount'))),
        (t('Currency', 'Devise'), (r) => r['currency']),
        (
          t('Status', 'Statut'),
          (r) => r['status'] == 'reversed' ? t('Reversed', 'Annulé') : t('Valid', 'Valide'),
        ),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          final on = bench.subject;
          return switch (bench.action) {
            'new' when work.can('PAYMENT_RECORD') =>
              on == null ? ChoosePayer(bench) : _forStudent(bench, on),
            'refund' when work.can('PAYMENT_REVERSE') =>
              on == null ? ChooseCredit(bench) : _refund(bench, on),
            _ => null,
          };
        }
        return Reads<PaymentFile>(
          key: ValueKey(id),
          topics: const ['money'],
          load: () => PaymentFile.load(work, context.book, id),
          waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
          failed: (context, error, retry) => ReadFailure(bench, error, retry),
          builder: (context, file) => bench.action == 'reverse' && file.reversible(work)
              ? _Reverse(bench, file)
              : _Payment(bench, file),
        );
      },
    );
  }

  static Widget _forStudent(Bench bench, String studentId) => Builder(
    builder: (context) => FormRead<StudentAccount>(
      bench,
      load: () async {
        final t = context.lang.t;
        final work = context.work;
        final person = !work.can('STUDENT_READ')
            ? null
            : (await studentsOf(work, [studentId]))[studentId];
        final account = await StudentAccount.load(
          work,
          studentId,
          name: person == null ? null : personName(person),
          classId: person?.opt('classId'),
        );
        if (!work.forStudent('PAYMENT_RECORD', studentId, account.classId)) {
          throw Refusal(
            t(
              'You cannot record payments for this student.',
              'Vous ne pouvez pas encaisser de paiement pour cet élève.',
            ),
          );
        }
        return account;
      },
      builder: (context, account) => PaymentForm(bench, account, onRecorded: bench.openId),
    ),
  );

  static Widget _refund(Bench bench, String studentId) => Builder(
    builder: (context) => FormRead<Json>(
      bench,
      load: () async {
        final t = context.lang.t;
        final accounts = await creditAccounts(context.work);
        return accounts.where((a) => a.id == studentId).firstOrNull ??
            (throw Refusal(t('This account holds no credit.', 'Ce compte n’a pas de crédit.')));
      },
      builder: (context, account) => RefundForm(bench, account, onRecorded: bench.openId),
    ),
  );
}

class _Amount extends StatelessWidget {
  const _Amount(this.row);
  final Json row;

  @override
  Widget build(BuildContext context) => Text(
    '${row['kind'] == 'disbursement' ? '− ' : ''}${context.money(row.i('amount'), row.opt('currency'))}',
    style: context.type.titleSmall!.copyWith(
      fontFeatures: tabular,
      color: row['status'] == 'reversed' ? context.ed.muted : null,
      decoration: row['status'] == 'reversed' ? TextDecoration.lineThrough : null,
    ),
  );
}

class PaymentStatus extends StatelessWidget {
  const PaymentStatus(this.row, {super.key});
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return row['status'] == 'reversed'
        ? StatusPill(t('Reversed', 'Annulé'))
        : row['kind'] == 'disbursement'
        ? StatusPill(t('Refund', 'Remboursé'), tone: Tone.warn)
        : StatusPill(t('Received', 'Reçu'), tone: Tone.ok);
  }
}

/// A payment with what it was used for.
class PaymentFile {
  const PaymentFile(this.payment, this.uses, this.bills, this.available, this.names);
  final Json payment;

  /// What the payment settles today.
  final List<Json> uses;

  /// The student's bills by id, to name what was settled.
  final Map<String, Json> bills;
  final int available;
  final Map<String, String> names;

  int get used => total(uses);
  bool get received => payment['kind'] == 'receipt';
  bool get valid => payment['status'] == 'recorded';
  bool reversible(Workspace work) =>
      received && valid && moneyRight(work, 'PAYMENT_REVERSE', payment);

  static Future<PaymentFile> load(Workspace work, Book book, String id) async {
    final payment = await findPayment(work, id);
    if (payment == null) throw ApiError(404, null);
    final student = payment.s('studentId');
    final (history, bills, summary, names, classes) = await (
      accountHistory(work, payment.s('accountId')),
      allCharges(work, {'studentId': student}),
      work.client.runQuery('get-student-finance-summary', {
        'studentId': student,
        'academicYearId': work.yearId,
      }),
      colleagues(work, [payment.opt('recordedById'), payment.opt('reversedById')]),
      classNames(book),
    ).wait;
    return PaymentFile(
      {...payment, 'className': classes[payment['classId']]},
      activeAllocations(history, paymentId: id),
      {for (final bill in bills) bill.id: bill},
      summary.obj('available').i('amount'),
      names,
    );
  }
}

class _Payment extends StatelessWidget {
  const _Payment(this.bench, this.file);
  final Bench bench;
  final PaymentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final payment = file.payment;
    final free = payment.i('amount') - file.used;
    final documents = [
      if (file.received && file.valid) ...[
        'receipt.v1',
        if (file.uses.isNotEmpty) 'settlement-quittance.v1',
      ],
    ];
    return Inspector(
      cards: true,
      title: context.money(payment.i('amount'), payment.opt('currency')),
      subtitle: Text(
        [
          file.received ? t('Payment', 'Paiement') : t('Refund', 'Remboursement'),
          lang.date(payment.day('paymentDate')),
        ].join(' · '),
      ),
      status: [PaymentStatus(payment)],
      onClose: bench.close,
      actions: [
        for (final (i, template) in documents.indexed)
          AsyncButton(
            label: documentName(template, t),
            icon: Icons.picture_as_pdf_outlined,
            primary: i == 0,
            onPressed: () => requestDocument(
              context,
              template: template,
              source: payment.id,
              studentId: payment.s('studentId'),
            ),
          ),
        if (file.reversible(work))
          TextButton(
            onPressed: () => bench.act('reverse'),
            child: Text(t('Reverse', 'Annuler ce paiement')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('Student', 'Élève'),
            children: [
              PersonLink(
                {'id': payment.s('studentId'), 'name': payment.s('studentName')},
                kind: 'student',
                detail: payment.opt('className'),
              ),
            ],
          ),
          if (!file.valid) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                [
                  t('Reversed', 'Annulé'),
                  lang.dateTime(schoolTime(work, payment.opt('reversedAt'))),
                  ?file.names[payment['reversedById']],
                ].join(' · '),
                tone: Tone.warn,
              ),
            ),
          ],
          SectionCard(
            t('Details', 'Détails'),
            children: [
              Facts([
                (t('How', 'Mode'), methodName(payment.opt('method'), t)),
                if (payment.opt('reference') case final value?)
                  (t('Reference', 'Référence'), value),
                if (payment.opt('notes') case final value?) (t('Note', 'Note'), value),
                (
                  t('Recorded', 'Enregistré'),
                  [
                    lang.dateTime(schoolTime(work, payment.opt('createdAt'))),
                    ?file.names[payment['recordedById']],
                  ].join(' · '),
                ),
              ]),
            ],
          ),
          if (file.received && file.valid)
            SectionCard(
              t('What it paid', 'Ce qu’il règle'),
              children: [
                Ruled(gap: 2, [
                  for (final use in file.uses)
                    RowTap(
                      onTap: file.bills.containsKey(use['chargeId'])
                          ? () => context.nav.open(
                              '/finance/billing/${Uri.encodeComponent(use.s('chargeId'))}',
                            )
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: SumLine(
                          file.bills[use['chargeId']]?.opt('label') ?? t('A bill', 'Une facture'),
                          context.money(use.i('amount')),
                        ),
                      ),
                    ),
                  if (free > 0)
                    SumLine(
                      t('Kept as credit, or used since', 'Gardé en crédit, ou utilisé depuis'),
                      context.money(free),
                    ),
                ]),
                const Divider(height: Gap.lg),
                SumLine(
                  t('Credit on the account today', 'Crédit du compte aujourd’hui'),
                  context.money(file.available),
                  strong: true,
                ),
              ],
            ),
          SectionCard(
            t('PDFs', 'PDF'),
            children: [
              IssuedDocuments(
                where: {'studentId': payment.s('studentId'), 'academicYearId': work.yearId},
                only: (row) => row['sourceId'] == payment.id,
                name: payment.s('studentName'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Reverse extends StatelessWidget {
  const _Reverse(this.bench, this.file);
  final Bench bench;
  final PaymentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final payment = file.payment;
    final amount = payment.i('amount');
    final mayRelease = file.uses.isNotEmpty && moneyRight(work, 'PAYMENT_ALLOCATE', payment);
    int after(bool release) => file.available + (release ? file.used : 0) - amount;
    final blocked = after(mayRelease) < 0;
    bool releases(FormValues values) => mayRelease && values['release'] == true;
    if (blocked) {
      return Inspector(
        title: t('Reverse this payment', 'Annuler ce paiement'),
        onClose: bench.endAction,
        child: Notice(
          file.uses.isNotEmpty
              ? t(
                  'This money pays bills, and your access does not include taking it back from them. Ask a colleague who can.',
                  'Cette somme règle des factures et vos droits ne permettent pas de l’en retirer. Adressez-vous à un collègue habilité.',
                )
              : t(
                  'Its money has been used since: refunded, or put on bills from the account’s credit. Take it back from those bills first.',
                  'Cette somme a été utilisée depuis : remboursée, ou affectée à des factures depuis le crédit. Retirez-la d’abord de ces factures.',
                ),
          tone: Tone.warn,
        ),
      );
    }
    return FormPanel.on(
      bench,
      title: t('Reverse this payment', 'Annuler ce paiement'),
      subtitle: Text(
        [
          payment.s('studentName'),
          context.money(amount),
          lang.date(payment.day('paymentDate')),
        ].join(' · '),
      ),
      submit: t('Reverse the payment', 'Annuler le paiement'),
      danger: true,
      done: t('Payment reversed.', 'Paiement annulé.'),
      items: [
        NoteItem(
          t(
            'For a payment entered by mistake: the money was never received. If you are handing money back to the family, record a refund instead.',
            'Pour un paiement saisi par erreur : l’argent n’a pas été reçu. Si vous rendez de l’argent à la famille, enregistrez plutôt un remboursement.',
          ),
          tone: Tone.warn,
        ),
        if (mayRelease)
          ToggleItem(
            'release',
            t('Take it back from the bills it paid', 'Le retirer des factures qu’il règle'),
            initial: after(false) < 0,
            help: t(
              'Needed unless the account holds enough other credit.',
              'Nécessaire, sauf si le compte a assez d’autre crédit.',
            ),
          ),
        ViewItem((context, values) {
          final release = releases(values);
          return Surface(
            padding: const EdgeInsets.all(Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (release) ...[
                  Text(t('Owed again', 'De nouveau dû'), style: context.type.labelMedium),
                  for (final use in file.uses)
                    SumLine(
                      file.bills[use['chargeId']]?.opt('label') ?? t('A bill', 'Une facture'),
                      '+ ${context.money(use.i('amount'))}',
                    ),
                  const Divider(height: Gap.lg),
                ],
                SumLine(
                  t('Credit after', 'Crédit ensuite'),
                  context.money(after(release)),
                  strong: true,
                  alert: after(release) < 0,
                ),
              ],
            ),
          );
        }),
      ],
      onSubmit: (values) async {
        final release = releases(values);
        if (after(release) < 0) {
          throw Refusal(
            t(
              'The account does not hold enough credit. Take the payment back from its bills too.',
              'Le compte n’a pas assez de crédit. Retirez aussi le paiement de ses factures.',
            ),
          );
        }
        await context.session.run(
          'reverse-payment',
          {
            'paymentId': payment.id,
            if (release) 'reverseAllocationIds': [for (final use in file.uses) use.id],
          },
          touches: const ['money', 'documents'],
        );
      },
    );
  }
}
