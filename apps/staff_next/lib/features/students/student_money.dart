import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../money/charge_status.dart';
import '../shared/documents.dart';
import 'student_file.dart';

/// What the family owes and has paid this year.
class StudentMoney extends StatelessWidget {
  const StudentMoney(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  Future<(Json, List<Json>, Json?)> _load() async {
    final client = file.work.client;
    final query = {'studentId': file.id, 'academicYearId': file.work.yearId};
    final summary = await client.runQuery('get-student-finance-summary', query);
    final charges = <Json>[];
    while (true) {
      final page = await client.runQuery('get-finance-billing-page', {
        ...file.work.financeScope,
        'studentId': file.id,
        'offset': charges.length,
        'limit': 100,
      });
      charges.addAll(page.list('rows'));
      if (page.list('rows').isEmpty || charges.length >= page.i('total')) break;
    }
    final statement = summary.opt('accountId') == null
        ? null
        : await client.runQuery('get-student-account-statement', query);
    return (summary, charges, statement);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    if (file.work.yearId == null) {
      return Notice(t('Open a school year first.', 'Ouvrez d’abord une année scolaire.'));
    }
    return Reads<(Json, List<Json>, Json?)>(
      topics: const ['money'],
      load: _load,
      builder: (context, data) {
        final (summary, charges, statement) = data;
        final currency = summary.opt('currency');
        String money(Object? minor) => context.money(minor, currency);
        final due = summary.obj('outstanding').i('amount');
        final late = summary.obj('overdue').i('amount');
        final credit = summary.obj('available').i('amount');
        final documents = [
          if (statement != null && file.can('FINANCIAL_REPORT_READ')) 'account-statement.v1',
          if (due > 0) 'invoice.v1',
          if (late > 0) 'payment-reminder.v1',
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              t('Account', 'Compte'),
              children: [
                Wrap(
                  spacing: Gap.xxl,
                  runSpacing: Gap.md,
                  children: [
                    _Sum(t('Left to pay', 'Reste à payer'), money(due)),
                    _Sum(t('Of which late', 'Dont en retard'), money(late), alert: late > 0),
                    _Sum(t('Credit on the account', 'Crédit du compte'), money(credit)),
                  ],
                ),
                const SizedBox(height: Gap.md),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    if (file.can('PAYMENT_RECORD'))
                      FilledButton.tonal(
                        onPressed: () =>
                            context.nav.open('/finance/payment', {'do': 'new', 'on': file.id}),
                        child: Text(t('Record a payment', 'Encaisser un paiement')),
                      ),
                    for (final template in documents)
                      AsyncButton(
                        label: t(
                          '${documentName(template, t)} (PDF)',
                          '${documentName(template, t)} (PDF)',
                        ),
                        icon: Icons.picture_as_pdf_outlined,
                        onPressed: () => requestDocument(
                          context,
                          template: template,
                          source: '${file.account}:$currency',
                          studentId: file.id,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            SectionCard(
              t('Bills', 'Factures'),
              children: [
                if (charges.isEmpty)
                  Text(t('Nothing billed this year.', 'Rien n’est facturé cette année.'))
                else
                  Ruled(gap: 0, [
                    for (final row in charges)
                      RowTap(
                        onTap: () =>
                            context.nav.open('/finance/billing/${Uri.encodeComponent(row.id)}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: TwoLine(
                                  row.s('label'),
                                  row['dueDate'] == null
                                      ? null
                                      : t(
                                          'Due ${lang.date(row.day('dueDate'))}',
                                          'Échéance ${lang.date(row.day('dueDate'))}',
                                        ),
                                ),
                              ),
                              if (largeText(context))
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(money(row['remaining']), textAlign: TextAlign.end),
                                      ChargeStatus.of(row),
                                    ],
                                  ),
                                ),
                              if (!largeText(context)) ...[
                                Text(
                                  money(row['remaining']),
                                  style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                                ),
                                const SizedBox(width: Gap.md),
                                ChargeStatus.of(row),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ]),
              ],
            ),
            if (statement != null)
              SectionCard(
                t('Account movements', 'Mouvements du compte'),
                children: [
                  if (statement.list('entries').isEmpty)
                    Text(t('No movement yet.', 'Aucun mouvement.'))
                  else
                    Ruled(gap: 0, [
                      for (final row in statement.list('entries').reversed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Expanded(
                                child: TwoLine(
                                  movementName(row, t),
                                  lang.date(
                                    (row.opt('effectiveAt') ?? row.s('recordedAt'))
                                        .split('T')
                                        .first,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${row['direction'] == 'credit' ? '+' : '−'} ${money(row['amount'])}',
                                    style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                                  ),
                                  Text(
                                    t(
                                      'Credit after: ${money(row['resultingAvailableBalance'])}',
                                      'Crédit après : ${money(row['resultingAvailableBalance'])}',
                                    ),
                                    style: context.type.labelSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ]),
                ],
              ),
            SectionCard(
              t('PDFs', 'PDF'),
              children: [
                IssuedDocuments(
                  where: {'studentId': file.id, 'academicYearId': file.work.yearId},
                  only: (row) => const {
                    'invoice.v1',
                    'account-statement.v1',
                    'payment-reminder.v1',
                    'receipt.v1',
                    'settlement-quittance.v1',
                  }.contains(row['templateKey']),
                  name: file.name,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.label, this.value, {this.alert = false});
  final String label, value;
  final bool alert;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.type.labelSmall),
      Text(
        value,
        style: context.type.titleLarge!.copyWith(
          fontFeatures: tabular,
          color: alert ? context.ed.danger : null,
        ),
      ),
    ],
  );
}
