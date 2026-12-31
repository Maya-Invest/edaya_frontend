import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/shell.dart' show Gate;
import '../../core/listing.dart';
import '../../core/scope.dart';
import 'accounts.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';

bool checksMoney(Workspace work) =>
    work.scopes('FINANCIAL_REPORT_READ').any((scope) => scope is SchoolGrantScope);

/// Compares every balance shown to families with the entries behind it.
class BalanceCheckPage extends StatelessWidget {
  const BalanceCheckPage({super.key});

  static Future<ListPage> _load(Workspace work, ListQuery query) async {
    final data = await work.client.runQuery('get-finance-reconciliation', {
      'schoolId': work.schoolId,
      'academicYearId': ?work.yearId,
    });
    if (data['schoolId'] != work.schoolId || data['academicYearId'] != work.yearId) {
      throw const FormatException('Wrong scope');
    }
    Json row(Json x, {required bool account}) => {
      'id': '${account ? 'account' : 'charge'}:${x.s(account ? 'accountId' : 'chargeId')}',
      'record': x.s(account ? 'accountId' : 'chargeId'),
      'kind': account ? 'account' : 'charge',
      'studentId': x.s('studentId'),
      'shown': x.i(account ? 'projectedAvailable' : 'projectedAllocated'),
      'entries': x.i(account ? 'entrySum' : 'settlement'),
      'difference': x.i('difference'),
    };
    final rows = [
      for (final x in data.list('accounts')) row(x, account: true),
      for (final x in data.list('charges')) row(x, account: false),
    ];
    final wrong = rows.where((x) => x.i('difference') != 0).length;
    // A verdict that does not match its own lines is never shown as good news.
    if (data['balanced'] != (wrong == 0) ||
        rows.any((x) => x.i('shown') - x.i('entries') != x.i('difference'))) {
      throw const FormatException('Inconsistent totals');
    }
    final all = query['show'] == 'all';
    final kept = [
      for (final x in rows)
        if ((all || x.i('difference') != 0) && (query['kind'] ?? x['kind']) == x['kind']) x,
    ]..sort((a, b) => b.i('difference').abs().compareTo(a.i('difference').abs()));
    // Names are looked up for what can be read on one page. A search needs
    // them all.
    final searching = query.text.isNotEmpty;
    final shown = searching ? kept : kept.skip(query.offset).take(pageSize).toList();
    final people = work.can('STUDENT_READ')
        ? await studentsOf(work, [for (final x in shown) x.s('studentId')])
        : const <String, Json>{};
    final named = [
      for (final x in shown)
        {
          ...x,
          'student': people[x['studentId']] == null ? null : personName(people[x['studentId']]!),
        },
    ];
    final extra = (
      accounts: data.list('accounts').length,
      charges: data.list('charges').length,
      wrong: wrong,
    );
    if (searching) {
      return ListPage.all(
        named,
        query,
        search: (x) => [x['student'], x['studentId'], x['record']],
        extra: extra,
      );
    }
    return ListPage(
      named,
      offset: query.offset,
      total: kept.length,
      more: query.offset + named.length < kept.length,
      extra: extra,
    );
  }

  @override
  Widget build(BuildContext context) =>
      Gate((_) => checksMoney(context.work), child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final money = schoolMoney(work);
    String kind(Json row) => row['kind'] == 'account'
        ? t('Account credit', 'Crédit du compte')
        : t('Amount paid on a bill', 'Montant réglé d’une facture');
    return ListBench(
      base: '/finance/checks',
      title: t('Balance check', 'Contrôle des soldes'),
      topics: const ['money'],
      load: (query) => _load(work, query),
      search: t('Student or reference', 'Élève ou référence'),
      labelOf: (row) => '${kind(row)}, ${row.opt('student') ?? row.s('studentId')}',
      emptyIcon: Icons.fact_check_outlined,
      emptyTitle: t('No difference', 'Aucun écart'),
      emptyDetail: t(
        'Turn off “Only differences” to see every account and bill.',
        'Désactivez « Écarts seulement » pour voir tous les comptes et factures.',
      ),
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('What', 'Objet'),
          value: bench.filterOrNull('kind'),
          options: {
            'account': t('Account credits', 'Crédits des comptes'),
            'charge': t('Bills', 'Factures'),
          },
          onChanged: (value) => bench.setFilter({'kind': value}),
        ),
        FilterChip(
          label: Text(t('Only differences', 'Écarts seulement')),
          selected: bench.filter('show') != 'all',
          onSelected: (on) => bench.setFilter({'show': on ? null : 'all'}),
        ),
      ],
      intro: (context, bench, page) => switch (page?.extra) {
        (:final int accounts, :final int charges, :final int wrong) => Notice(
          [
            wrong == 0
                ? t(
                    'Everything agrees: ${lang.number(accounts)} accounts and ${lang.number(charges)} bills match their entries.',
                    'Tout concorde : ${lang.number(accounts)} comptes et ${lang.number(charges)} factures correspondent à leurs écritures.',
                  )
                : wrong == 1
                ? t(
                    '1 balance does not match its entries. Do not correct it by hand: report it with its reference.',
                    '1 solde ne correspond pas à ses écritures. Ne le corrigez pas à la main : signalez-le avec sa référence.',
                  )
                : t(
                    '${lang.number(wrong)} balances do not match their entries. Do not correct them by hand: report them with their references.',
                    '${lang.number(wrong)} soldes ne correspondent pas à leurs écritures. Ne les corrigez pas à la main : signalez-les avec leurs références.',
                  ),
            t(
              'This check does not notice a payment typed twice or for the wrong student.',
              'Ce contrôle ne repère pas un paiement saisi deux fois ou pour le mauvais élève.',
            ),
          ].join(' '),
          tone: wrong == 0 ? Tone.ok : Tone.danger,
        ),
        _ => null,
      },
      columns: [
        Col(
          label: t('Student', 'Élève'),
          flex: 3,
          cell: (_, row) =>
              TwoLine(row.opt('student') ?? t('Student not shown', 'Élève non affiché'), kind(row)),
        ),
        Col(
          label: t('Shown', 'Affiché'),
          width: 140,
          end: true,
          from: 560,
          cell: (context, row) => Cell(context.money(row.i('shown'))),
        ),
        Col(
          label: t('From entries', 'D’après les écritures'),
          width: 160,
          end: true,
          from: 720,
          cell: (context, row) => Cell(context.money(row.i('entries'))),
        ),
        Col(
          label: t('Difference', 'Écart'),
          width: 150,
          end: true,
          cell: (context, row) => row.i('difference') == 0
              ? StatusPill(t('Correct', 'Correct'), tone: Tone.ok)
              : Text(
                  context.money(row.i('difference')),
                  style: context.type.titleSmall!.copyWith(
                    color: context.ed.danger,
                    fontFeatures: tabular,
                  ),
                ),
        ),
      ],
      csvName: 'balance-check',
      csv: [
        (t('Kind', 'Nature'), kind),
        (t('Reference', 'Référence'), (r) => r['record']),
        (t('Student', 'Élève'), (r) => r['student']),
        (t('Student reference', 'Référence élève'), (r) => r['studentId']),
        (t('Shown', 'Affiché'), (r) => money.input(r.i('shown'))),
        (t('From entries', 'D’après les écritures'), (r) => money.input(r.i('entries'))),
        (t('Difference', 'Écart'), (r) => money.input(r.i('difference'))),
      ],
      panel: (context, bench, id, row) {
        if (id == null) return null;
        if (row == null) return MissingRecord(bench);
        final charge = row['kind'] == 'charge';
        return Inspector(
          cards: true,
          title: kind(row),
          status: [
            row.i('difference') == 0
                ? StatusPill(t('Correct', 'Correct'), tone: Tone.ok)
                : StatusPill(t('Does not match', 'Écart'), tone: Tone.danger),
          ],
          onClose: bench.close,
          actions: [
            if (charge && work.can('PAYMENT_READ'))
              OutlinedButton(
                onPressed: () =>
                    context.nav.open('/finance/billing/${Uri.encodeComponent(row.s('record'))}'),
                child: Text(t('Open the bill', 'Ouvrir la facture')),
              ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (row.opt('student') case final name?)
                SectionCard(
                  t('Student', 'Élève'),
                  children: [
                    PersonLink({'id': row.s('studentId'), 'name': name}, kind: 'student'),
                  ],
                ),
              SectionCard(
                t('The two amounts', 'Les deux montants'),
                children: [
                  Facts([
                    (t('Shown', 'Affiché'), context.money(row.i('shown'))),
                    (t('From entries', 'D’après les écritures'), context.money(row.i('entries'))),
                    (t('Difference', 'Écart'), context.money(row.i('difference'))),
                  ]),
                  const SizedBox(height: Gap.md),
                  CopyableId(row.s('record')),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Tells the people who read finance reports that a balance is wrong. While
/// every balance agrees it says nothing.
class BalanceAlert extends StatelessWidget {
  const BalanceAlert({super.key});

  @override
  Widget build(BuildContext context) {
    if (!checksMoney(context.work)) return const SizedBox.shrink();
    final t = context.t;
    return Reads<int>(
      load: context.book.wrongBalances,
      waiting: const SizedBox.shrink(),
      failed: (_, _, _) => const SizedBox.shrink(),
      builder: (context, wrong) => wrong == 0
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                wrong == 1
                    ? t(
                        '1 balance does not match its entries.',
                        '1 solde ne correspond pas à ses écritures.',
                      )
                    : t(
                        '$wrong balances do not match their entries.',
                        '$wrong soldes ne correspondent pas à leurs écritures.',
                      ),
                tone: Tone.danger,
                live: true,
                action: TextButton(
                  onPressed: () => context.nav.open('/finance/checks'),
                  child: Text(t('See the differences', 'Voir les écarts')),
                ),
              ),
            ),
    );
  }
}
