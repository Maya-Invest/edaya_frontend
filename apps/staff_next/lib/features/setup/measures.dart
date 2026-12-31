import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'reference_lists.dart';

/// Sanctions and rewards offered when an incident is resolved.
class MeasuresPage extends StatelessWidget {
  const MeasuresPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = holds(work, 'DISCIPLINE_VALIDATE');
    final kinds = {'sanction': t('Sanction', 'Sanction'), 'reward': t('Reward', 'Récompense')};
    return ListBench(
      base: '/configuration/other/discipline',
      title: t('Rewards and sanctions', 'Récompenses et sanctions'),
      topics: const ['measures'],
      search: t('Name or description', 'Nom ou description'),
      load: (query) async => ListPage.all(
        await work.client.disciplinaryActions.listAll({'schoolId': work.schoolId}),
        query,
        search: (row) => [row['name'], row['description']],
        where: (row) => query['kind'] == null || row['kind'] == query['kind'],
      ),
      labelOf: (row) => row.s('name'),
      emptyTitle: t('No measure yet', 'Aucune mesure pour le moment'),
      emptyIcon: Icons.gavel_outlined,
      actions: (context, bench, _) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New measure', 'Nouvelle mesure')),
          ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Kind', 'Type'),
          value: bench.filterOrNull('kind'),
          options: kinds,
          onChanged: (value) => bench.setFilter({'kind': value}),
        ),
      ],
      columns: [
        Col(
          label: t('Measure', 'Mesure'),
          flex: 4,
          cell: (_, row) => TwoLine(row.s('name'), row.opt('description')),
        ),
        Col(
          label: t('Kind', 'Type'),
          width: 130,
          cell: (_, row) => StatusPill(
            kinds[row['kind']] ?? row.s('kind'),
            tone: row['kind'] == 'reward' ? Tone.ok : Tone.warn,
          ),
        ),
        Col(
          label: t('Severity', 'Gravité'),
          width: 90,
          end: true,
          from: 560,
          cell: (_, row) => Cell(row.opt('severity') ?? '—'),
        ),
        Col(
          label: t('Usual length', 'Durée habituelle'),
          width: 130,
          end: true,
          from: 640,
          cell: (_, row) => Cell(
            row.n('defaultDurationDays') == null
                ? '—'
                : t(
                    '${row.i('defaultDurationDays')} days',
                    '${row.i('defaultDurationDays')} jours',
                  ),
          ),
        ),
      ],
      csvName: 'disciplinary-catalog',
      csv: [
        (t('Measure', 'Mesure'), (r) => r['name']),
        (t('Kind', 'Type'), (r) => kinds[r['kind']]),
        (t('Severity', 'Gravité'), (r) => r['severity']),
        (t('Description', 'Description'), (r) => r['description']),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return bench.action == 'new' && manages ? _form(context, bench, null, kinds) : null;
        }
        if (row == null) return MissingRecord(bench);
        if (manages) return _form(context, bench, row, kinds);
        return Inspector(
          cards: true,
          title: row.s('name'),
          onClose: bench.close,
          status: [StatusPill(kinds[row['kind']] ?? '')],
          child: SectionCard(
            t('Description', 'Description'),
            children: [Text(row.opt('description') ?? t('No description.', 'Aucune description.'))],
          ),
        );
      },
    );
  }

  Widget _form(BuildContext context, Bench bench, Json? row, Map<String, String> kinds) {
    final t = context.t;
    final session = context.session;
    String? whole(String value) => value.trim().isEmpty || (int.tryParse(value.trim()) ?? 0) > 0
        ? null
        : t('Enter a whole number above zero.', 'Saisissez un nombre entier supérieur à zéro.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FormPanel(
            key: ValueKey(row?.id),
            title: row?.s('name') ?? t('New measure', 'Nouvelle mesure'),
            submit: row == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
            done: t('Saved.', 'Enregistré.'),
            allowUnchanged: row == null,
            onClose: bench.close,
            items: [
              ChoiceItem(
                'kind',
                t('Kind', 'Type'),
                initial: row?.opt('kind') ?? 'sanction',
                options: kinds,
              ),
              TextItem('name', t('Name', 'Nom'), initial: row?.s('name') ?? '', max: 100),
              TextItem(
                'shortName',
                t('Short name', 'Nom court'),
                initial: row?.s('shortName') ?? '',
                required: false,
                max: 32,
              ),
              PairItem(
                TextItem(
                  'severity',
                  t('Severity', 'Gravité'),
                  initial: row?.s('severity') ?? '',
                  required: false,
                  kind: TextInputType.number,
                  check: whole,
                ),
                TextItem(
                  'defaultDurationDays',
                  t('Usual length, in days', 'Durée habituelle, en jours'),
                  initial: row?.s('defaultDurationDays') ?? '',
                  required: false,
                  kind: TextInputType.number,
                  check: whole,
                ),
              ),
              TextItem(
                'description',
                t('Description', 'Description'),
                initial: row?.s('description') ?? '',
                required: false,
                lines: 3,
              ),
            ],
            onSubmit: (values) => session.run(
              'configure-disciplinary-action',
              {
                'id': row?.id ?? 'disc-${values[PanelForm.identity]}',
                'kind': values['kind'],
                'name': values.s('name'),
                'shortName': values.opt('shortName') ?? shorten(values.s('name')),
                'severity': values.n('severity'),
                'defaultDurationDays': values.n('defaultDurationDays'),
                'description': values.opt('description'),
              },
              touches: const ['measures'],
            ),
          ),
        ),
        if (row != null)
          DeleteBar(
            name: row.s('name'),
            detail: t(
              'Incidents already resolved keep what was decided.',
              'Les incidents déjà traités gardent la décision prise.',
            ),
            onDelete: () => session.run(
              'remove-disciplinary-action',
              {'disciplinaryActionId': row.id},
              touches: const ['measures'],
            ),
            onGone: bench.close,
          ),
      ],
    );
  }
}
