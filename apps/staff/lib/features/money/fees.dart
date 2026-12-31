import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/nav.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'accounts.dart';
import 'billing.dart';
import 'fee_assign.dart';
import 'fee_form.dart';
import 'fee_words.dart';

/// What the school charges for this year.
class FeesPage extends StatelessWidget {
  const FeesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final money = schoolMoney(work);
    final manages = managesFees(work);
    return ListBench(
      base: '/finance/fees',
      title: t('Fees', 'Frais scolaires'),
      byPath: true,
      panelWidth: 560,
      topics: const ['fees'],
      defaults: const {'status': 'active'},
      load: (query) async => ListPage.all(
        await loadFees(work),
        query,
        search: (row) => [row['name'], row['shortName'], row['description']],
        where: (row) =>
            row['status'] == (query['status'] ?? 'active') &&
            (query['category'] == null || row['category'] == query['category']),
      ),
      search: t('Name of the fee', 'Nom des frais'),
      labelOf: (row) => row.s('name'),
      emptyIcon: Icons.receipt_long_outlined,
      emptyTitle: work.yearId == null
          ? t('Open a school year first', 'Ouvrez d’abord une année scolaire')
          : t('No fee in use this year', 'Aucun frais en service cette année'),
      emptyDetail: !manages
          ? null
          : t(
              'Add what families pay for: tuition, canteen, transport. You can then bill a class at once.',
              'Ajoutez ce que les familles paient : scolarité, cantine, transport. Vous pourrez ensuite facturer une classe entière.',
            ),
      actions: (context, bench, _) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New fee', 'Nouveaux frais')),
          ),
      ],
      filters: (context, bench) => [
        Segmented<String>(
          label: t('Status', 'Statut'),
          value: bench.filter('status'),
          options: {for (final s in feeStatuses) s: feeStatus(s, t)},
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
        ChoiceFilter<String>(
          label: t('Category', 'Catégorie'),
          value: bench.filterOrNull('category'),
          options: {for (final c in feeCategories) c: feeCategory(c, t)},
          onChanged: (value) => bench.setFilter({'category': value}),
        ),
      ],
      leading: (context, row) =>
          Icon(feeIcon(row.opt('category')), size: 20, color: context.ed.muted),
      columns: [
        Col(
          label: t('Fee', 'Frais'),
          flex: 3,
          cell: (_, row) => TwoLine(row.s('name'), feeCategory(row.opt('category'), t)),
        ),
        Col(
          label: t('Payment', 'Paiement'),
          flex: 2,
          from: 620,
          cell: (_, row) => Cell(feeSchedule(row, lang)),
        ),
        Col(
          label: t('Billed to', 'Facturé à'),
          flex: 2,
          from: 780,
          cell: (_, row) => Cell(feeMode(row, t)),
        ),
        Col(
          label: t('Price', 'Montant'),
          width: 140,
          end: true,
          cell: (context, row) => Text(
            context.money(row.i('defaultPrice'), row.opt('currency')),
            style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
          ),
        ),
      ],
      csvName: 'fees',
      csv: [
        (t('Fee', 'Frais'), (r) => r['name']),
        (t('Short name', 'Nom court'), (r) => r['shortName']),
        (t('Category', 'Catégorie'), (r) => feeCategory(r.opt('category'), t)),
        (t('Price', 'Montant'), (r) => money.input(r.i('defaultPrice'))),
        (t('Currency', 'Devise'), (r) => r['currency']),
        (t('Payment', 'Paiement'), (r) => feeSchedule(r, lang)),
        (t('Billed to', 'Facturé à'), (r) => feeMode(r, t)),
        (t('Status', 'Statut'), (r) => feeStatus(r.opt('status'), t)),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return bench.action == 'new' && manages ? _withOptions(bench, null) : null;
        }
        // A fee opened from a link may not be under the current filters.
        return Reads<Json?>(
          key: ValueKey(id),
          topics: const ['fees'],
          load: () async => (await loadFees(work)).where((f) => f.id == id).firstOrNull,
          waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
          failed: (context, error, retry) => ReadFailure(bench, error, retry),
          builder: (context, fee) {
            if (fee == null) return MissingRecord(bench);
            final edits =
                manages && (fee.obj('autoBilling')['mode'] == 'off' || automatesFees(work));
            return switch (bench.action) {
              'edit' when edits && fee['status'] != 'archived' => _withOptions(bench, fee),
              'assign' when work.can('PAYMENT_RECORD') => AssignFee(bench, fee: fee),
              'archive' when edits && fee['status'] == 'active' => _turn(
                context,
                bench,
                fee,
                on: false,
              ),
              'activate' when edits && fee['status'] != 'active' => _turn(
                context,
                bench,
                fee,
                on: true,
              ),
              _ => _Fee(bench, fee, edits: edits, manages: manages),
            };
          },
        );
      },
    );
  }

  static Widget _withOptions(Bench bench, Json? fee) => Builder(
    builder: (context) => FormRead<Json>(
      bench,
      load: () => context.work.client.runCommand('get-auto-billing-options', const {}),
      builder: (context, options) => feeForm(context, bench, fee: fee, options: options),
    ),
  );

  static Widget _turn(BuildContext context, Bench bench, Json fee, {required bool on}) {
    final t = context.t;
    final automatic = fee.obj('autoBilling')['mode'] != 'off';
    return FormPanel.on(
      bench,
      title: on ? t('Put in use', 'Mettre en service') : t('Archive the fee', 'Archiver les frais'),
      subtitle: Text(fee.s('name')),
      submit: on ? t('Put in use', 'Mettre en service') : t('Archive', 'Archiver'),
      danger: !on,
      done: on ? t('In use.', 'En service.') : t('Archived.', 'Archivés.'),
      items: [
        NoteItem(
          on
              ? automatic
                    ? t(
                        'Every student concerned who does not have this fee yet is billed at once.',
                        'Chaque élève concerné qui n’a pas encore ces frais est facturé immédiatement.',
                      )
                    : t(
                        'You can bill it to students again.',
                        'Vous pourrez de nouveau le facturer.',
                      )
              : [
                  t(
                    'It can no longer be billed. Bills already made stay due.',
                    'Il ne pourra plus être facturé. Les factures déjà créées restent dues.',
                  ),
                  if (automatic)
                    t('Automatic billing stops.', 'La facturation automatique s’arrête.'),
                ].join(' '),
          tone: automatic || !on ? Tone.warn : Tone.info,
        ),
      ],
      onSubmit: (_) => context.session.run(
        on ? 'activate-catalog-service' : 'archive-catalog-service',
        {'id': fee.id},
        touches: const ['fees', 'money'],
      ),
    );
  }
}

class _Fee extends StatelessWidget {
  const _Fee(this.bench, this.fee, {required this.edits, required this.manages});
  final Bench bench;
  final Json fee;
  final bool edits, manages;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final status = fee.s('status');
    final parts = fee.obj('billingTerms').list('installments');
    void bills(String due) =>
        context.nav.go(Nav.link('/finance/billing', {'fee': fee.id, 'due': due}));
    return Inspector(
      cards: true,
      title: fee.s('name'),
      leading: Icon(feeIcon(fee.opt('category')), color: context.ed.primary),
      subtitle: Text(
        [
          context.money(fee.i('defaultPrice'), fee.opt('currency')),
          feeCategory(fee.opt('category'), t),
        ].join(' · '),
      ),
      status: [StatusPill(feeStatus(status, t), tone: status == 'active' ? Tone.ok : Tone.neutral)],
      onClose: bench.close,
      actions: [
        if (status == 'active' && work.can('PAYMENT_RECORD') && work.can('STUDENT_READ'))
          FilledButton(
            onPressed: () => bench.act('assign'),
            child: Text(t('Bill students', 'Facturer des élèves')),
          ),
        if (edits && status != 'archived')
          OutlinedButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
        if (edits)
          TextButton(
            onPressed: () => bench.act(status == 'active' ? 'archive' : 'activate'),
            child: Text(
              status == 'active' ? t('Archive', 'Archiver') : t('Put in use', 'Mettre en service'),
            ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fee.opt('description') case final text?)
            SectionCard(t('Description', 'Description'), children: [Text(text)]),
          if (work.can('PAYMENT_READ'))
            Reads<Json>(
              key: ValueKey(fee.id),
              topics: const ['money'],
              load: () => work.client.runQuery('get-fee-finance-overview', {
                ...work.financeScope,
                'feeId': fee.id,
              }),
              builder: (context, sums) => SectionCard(
                t('Billed this year', 'Facturé cette année'),
                children: [
                  MoneyStrip(
                    flat: true,
                    billed: sums.i('netBilled'),
                    paid: sums.i('applied'),
                    left: sums.i('outstanding'),
                    late: sums.i('overdue'),
                    lateStudents: sums.i('overdueStudents'),
                    onLate: () => bills('overdue'),
                  ),
                  const SizedBox(height: Gap.sm),
                  PanelLink(
                    icon: Icons.request_quote_outlined,
                    label: t('See its bills', 'Voir ses factures'),
                    detail: t(
                      '${sums.i('studentsAssigned')} ${sums.i('studentsAssigned') == 1 ? 'student' : 'students'}',
                      '${sums.i('studentsAssigned')} élève${sums.i('studentsAssigned') > 1 ? 's' : ''}',
                    ),
                    onTap: () => bills('all'),
                  ),
                ],
              ),
            ),
          SectionCard(
            t('When it is paid', 'Quand il est payé'),
            children: [
              if (parts.isEmpty)
                Text(feeSchedule(fee, lang))
              else
                Ruled(gap: 0, [
                  for (final part in parts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: TwoLine(
                              part.s('label'),
                              part.opt('dueDate') == null
                                  ? t('No due date', 'Sans échéance')
                                  : lang.date(part.day('dueDate')),
                            ),
                          ),
                          Text(
                            '${lang.number(part.n('percentage') ?? 0)} %',
                            style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                          ),
                        ],
                      ),
                    ),
                ]),
            ],
          ),
          _Automation(fee, locked: manages && !edits),
        ],
      ),
    );
  }
}

/// Who the fee bills by itself, and how its last runs went.
class _Automation extends StatelessWidget {
  const _Automation(this.fee, {required this.locked});
  final Json fee;

  /// Changing it needs a right this person does not have.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final rule = fee.obj('autoBilling');
    final mode = rule['mode'];
    return Reads<(Json, List<Json>)>(
      key: ValueKey(fee.id),
      topics: const ['fees', 'billing-runs'],
      load: () async {
        final session = context.session;
        final (options, answer) = await (
          work.client.runCommand('get-auto-billing-options', const {}),
          work.client.runCommand('get-fee-auto-billing', {'catalogServiceId': fee.id}),
        ).wait;
        final runs = answer.list('runs');
        if (runs.any((r) => const {'pending', 'running'}.contains(r['status']))) {
          Future<void>.delayed(const Duration(seconds: 4), () {
            if (context.mounted) session.touch(const ['billing-runs', 'money']);
          });
        }
        return (options, runs);
      },
      builder: (context, data) {
        final (options, runs) = data;
        final grades = {for (final g in options.list('gradeLevels')) g.id: g.s('label')};
        final placements = {for (final p in options.list('placementStatuses')) p.id: p.s('label')};
        String list(String key, Map<String, String> names, String all) => rule[key] == null
            ? all
            : [for (final id in rule.strings(key)) names[id] ?? id].join(', ');
        final retries = automatesFees(work) && options['canConfigureAutomatic'] == true;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              t('Who is billed', 'Qui est facturé'),
              children: [
                Text(switch (mode) {
                  'all' => t(
                    'Every student, including those who join later.',
                    'Tous les élèves, y compris ceux qui arrivent plus tard.',
                  ),
                  'matching' => t(
                    'Students who match, including those who join later:',
                    'Les élèves concernés, y compris ceux qui arrivent plus tard :',
                  ),
                  _ => t(
                    'Only the students you bill by hand.',
                    'Seulement les élèves que vous facturez à la main.',
                  ),
                }),
                if (mode == 'matching')
                  Facts([
                    (
                      t('Levels', 'Niveaux'),
                      list('gradeLevelIds', grades, t('Every level', 'Tous les niveaux')),
                    ),
                    (
                      t('Placement', 'Placement'),
                      list('placementStatusIds', placements, t('Every status', 'Tous les statuts')),
                    ),
                  ]),
                if (locked) ...[
                  const SizedBox(height: Gap.md),
                  Notice(
                    t(
                      'This fee bills students by itself. Changing it needs the right to bill every student.',
                      'Ces frais sont facturés automatiquement. Les modifier demande le droit de facturer tous les élèves.',
                    ),
                  ),
                ],
              ],
            ),
            if (runs.isNotEmpty)
              SectionCard(
                t('Automatic billing', 'Facturations automatiques'),
                children: [
                  Ruled(gap: 0, [
                    for (final run in runs)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: TwoLine(
                                t(
                                  '${run.i('createdCount')} billed, ${run.i('skippedCount')} skipped',
                                  '${run.i('createdCount')} facturés, ${run.i('skippedCount')} ignorés',
                                ),
                                lang.dateTime(schoolTime(work, run.opt('createdAt'))),
                              ),
                            ),
                            if (run['status'] == 'failed' && retries)
                              AsyncButton(
                                label: t('Try again', 'Relancer'),
                                icon: Icons.refresh,
                                onPressed: () => runNow(
                                  context,
                                  () => context.session.run(
                                    'retry-auto-billing',
                                    {'runId': run.id},
                                    touches: const ['billing-runs', 'money'],
                                  ),
                                  done: t(
                                    'Started again for the students left out.',
                                    'Relancée pour les élèves restants.',
                                  ),
                                ),
                              ),
                            const SizedBox(width: Gap.sm),
                            switch (run['status']) {
                              'completed' => StatusPill(t('Done', 'Terminée'), tone: Tone.ok),
                              'failed' => StatusPill(t('Failed', 'Échec'), tone: Tone.danger),
                              _ => StatusPill(t('Running', 'En cours'), tone: Tone.info),
                            },
                          ],
                        ),
                      ),
                  ]),
                ],
              ),
          ],
        );
      },
    );
  }
}
