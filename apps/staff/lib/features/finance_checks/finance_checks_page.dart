import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'finance_checks_controller.dart';

class FinanceChecksPage extends LScopedView<FinanceChecksController> {
  const FinanceChecksPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => FinanceChecksController(
        scope.find<AppShellController>().session,
        work,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, FinanceChecksController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé.', 'Access denied.')));
    }
    return SingleChildScrollView(
      child: DeskPage(
        body: result(context, c, (data) {
          final n = data.differences;
          final items = c.matched;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskCollectionToolbar(
                search: DeskSearchField(
                  field: c.search,
                  label: t('Identifiant ou élève', 'Record or student ID'),
                  onChanged: c.type,
                  submit: c.type,
                ),
                resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                reset: (c.filters) > 0 ? c.resetFilters : null,
                filter: DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.filters,
                  children: [
                    DeskFilterChoice(
                      label: t('Type', 'Type'),
                      values: {
                        'all': t('Tout', 'All'),
                        'accounts': t('Comptes', 'Accounts'),
                        'charges': t('Frais', 'Charges'),
                      },
                      value: c.kind,
                      onChanged: c.filter,
                    ),
                    if (n > 0)
                      MenuItemButton(
                        leadingIcon: Icon(
                          c.differencesOnly
                              ? Icons.check_box_outlined
                              : Icons.check_box_outline_blank,
                        ),
                        onPressed: c.toggle,
                        child: Semantics(
                          checked: c.differencesOnly,
                          child: Text(
                            t('Écarts uniquement', 'Discrepancies only'),
                          ),
                        ),
                      ),
                  ],
                ),
                summary: context.labels.resultCount(items.length),
                menu: DeskCollectionMenu(
                  label: t('Actions du tableau', 'Table actions'),
                  commands: {
                    t('Actualiser', 'Refresh'): c.refresh,
                    t('Tout exporter en CSV', 'Export all as CSV'): c.export,
                  },
                ),
              ),
              if (c.failed)
                Text(
                  t(
                    'Exportation impossible. Réessayez.',
                    'Export failed. Try again.',
                  ),
                  style: TextStyle(color: context.colors.error),
                ),
              if (data.items.isEmpty)
                Text(
                  t(
                    'Aucune opération à contrôler.',
                    'No ledger activity to check.',
                  ),
                )
              else ...[
                DeskGroup([
                  Icon(
                    n == 0
                        ? Icons.check_circle_outline
                        : Icons.warning_amber_outlined,
                    size: Desk.icon,
                    color: n == 0
                        ? context.colors.primary
                        : context.colors.error,
                  ),
                  Text(
                    n == 0
                        ? t('Soldes vérifiés', 'Ledger balanced')
                        : n == 1
                        ? t('Un écart à vérifier', 'One discrepancy')
                        : t('$n écarts à vérifier', '$n discrepancies'),
                    style: context.type.titleMedium,
                  ),
                  Text(
                    t(
                      '${data.accounts} comptes · ${data.charges} frais · ${c.money.currency}',
                      '${data.accounts} accounts · ${data.charges} charges · ${c.money.currency}',
                    ),
                  ),
                ]),
                if (!work.can('OVERDUE_BALANCE_READ'))
                  Text(
                    t(
                      'Votre accès couvre uniquement les comptes.',
                      'Your access covers accounts only.',
                    ),
                  ),
                if (items.isEmpty)
                  Text(t('Aucun résultat.', 'No results found.')),
                if (items.isNotEmpty) _Rows(items.take(c.limit).toList()),
                if (items.length > c.limit)
                  TextButton(
                    onPressed: c.more,
                    child: Text(t('Afficher la suite', 'Show more')),
                  ),
              ],
            ],
          );
        }),
      ),
    );
  }
}

class _Rows extends LView<FinanceChecksController> {
  const _Rows(this.items);
  final List<FinanceCheck> items;
  @override
  Widget buildView(BuildContext context, FinanceChecksController controller) {
    final l = context.labels;
    final t = l.t;
    final money = controller.money;
    String show(int value) => money.formatNumber(value, l.language);
    Widget line(List<Widget> values) => Row(
      spacing: Desk.inset,
      children: [
        for (final (i, value) in values.indexed)
          Expanded(
            flex: const [5, 3, 3, 3][i],
            child: Align(
              alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight,
              child: value,
            ),
          ),
      ],
    );
    Widget group(bool account, List<FinanceCheck> records) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Desk.related),
            child: line([
              for (final label in [
                account
                    ? t('Compte et élève', 'Account and student')
                    : t('Frais et élève', 'Charge and student'),
                account
                    ? t('Crédit disponible', 'Available credit')
                    : t('Montant imputé', 'Applied'),
                account
                    ? t('Total des écritures', 'Entry sum')
                    : t('Règlements', 'Settlements'),
                t('Écart', 'Difference'),
              ])
                Text(label, style: context.type.labelMedium),
            ]),
          ),
          const Divider(height: 1),
          for (final row in records) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Desk.related),
              child: line([
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.student, style: context.type.titleSmall),
                    Text(row.id, style: context.type.bodySmall),
                  ],
                ),
                for (final (i, n) in [
                  row.projected,
                  row.actual,
                  row.difference,
                ].indexed)
                  Text(
                    show(n),
                    textAlign: TextAlign.end,
                    style: context.type.bodyMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: i == 2 && row.differs
                          ? context.colors.error
                          : null,
                    ),
                  ),
              ]),
            ),
            const Divider(height: 1),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >=
            MediaQuery.textScalerOf(context).scale(Desk.maxReading);
        final accounts = items.where((r) => r.account).toList();
        final charges = items.where((r) => !r.account).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (wide) ...[
              if (accounts.isNotEmpty) group(true, accounts),
              if (charges.isNotEmpty) group(false, charges),
            ] else
              for (final r in items) ...[_Check(r), const Divider(height: 1)],
          ],
        );
      },
    );
  }
}

class _Check extends LView<FinanceChecksController> {
  const _Check(this.row);
  final FinanceCheck row;
  @override
  Widget buildView(BuildContext context, FinanceChecksController controller) {
    final l = context.labels;
    final t = l.t;
    final r = row;
    String show(int amount) =>
        controller.money.formatNumber(amount, l.language);
    return DeskGroup([
      SizedBox(
        width: Desk.search,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.micro,
          children: [
            Text(
              [
                r.account ? t('Compte', 'Account') : t('Frais', 'Charge'),
                r.student,
              ].join(' · '),
              style: context.type.titleSmall,
            ),
            Text(r.id, style: context.type.bodySmall),
          ],
        ),
      ),
      for (final (title, value, alert) in [
        (
          r.account
              ? t('Crédit disponible', 'Available credit')
              : t('Montant imputé', 'Applied'),
          r.projected,
          false,
        ),
        (
          r.account
              ? t('Total des écritures', 'Entry sum')
              : t('Règlements', 'Settlements'),
          r.actual,
          false,
        ),
        (t('Écart', 'Difference'), r.difference, r.differs),
      ])
        SizedBox(
          width: Desk.facet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Desk.micro,
            children: [
              Text(title, style: context.type.bodySmall),
              Text(
                show(value),
                style: context.type.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: alert ? context.colors.error : null,
                ),
              ),
            ],
          ),
        ),
    ]);
  }
}
