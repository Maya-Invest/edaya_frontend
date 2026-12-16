import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'fee.dart';
import 'fee_editor_controller.dart';
import 'fees_controller.dart';
import 'fee_runs_controller.dart';
import 'fee_assignment.dart';

part 'fee_editor.dart';
part 'fee_detail.dart';

extension _Words on StaffLabels {
  String label(String value) => switch (value) {
    'tuition' => t('Scolarité', 'Tuition'),
    'transport' => t('Transport', 'Transport'),
    'meals' => t('Cantine', 'Meals'),
    'materials' => t('Fournitures', 'Supplies'),
    'activities' => t('Activités', 'Activities'),
    'other' => t('Autre', 'Other'),
    'off' => t('Manuelle', 'Manual'),
    'all' => t('Tous les élèves', 'All students'),
    'matching' => t('Selon les critères', 'By criteria'),
    _ => status(value),
  };
  String action(FeeAction key) => switch (key) {
    FeeAction.create => t('Ajouter des frais', 'Add fee'),
    FeeAction.edit => t('Modifier', 'Edit'),
    FeeAction.archive => t('Archiver', 'Archive'),
    FeeAction.activate => t('Activer', 'Activate'),
  };
  String count(int value) => value == 1
      ? t('1 élève', '1 student')
      : t('$value élèves', '$value students');
  String date(String value) => SchoolDates.displayDate(value, language);
}

Widget _amount(
  BuildContext context,
  String value, {
  bool metric = false,
  bool alert = false,
}) => Text(
  value,
  style: (metric ? context.type.titleLarge : context.type.titleMedium)
      ?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
        color: alert ? context.colors.error : null,
      ),
);

class FeesPage extends LScopedView<FeesController> {
  const FeesPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => FeesController(scope.find<AppShellController>()));
  }

  @override
  Widget buildView(BuildContext context, FeesController controller) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(
        child: Text(
          work.yearId == null
              ? t('Aucune année scolaire.', 'No school year.')
              : t('Accès refusé.', 'Access denied.'),
        ),
      );
    }
    return result(context, c, (_) {
      Widget? editor;
      if (c.request case final target?) {
        editor = _Editor(target, key: ValueKey(target));
      }
      if (c.assigning && c.assignable) {
        editor = FeeAssignment(
          [c.item!],
          fixedId: c.id,
          cancel: c.close,
          done: c.assigned,
          key: ValueKey(c.item),
        );
      }
      if (editor == null &&
          (c.modal != null || c.assigning || c.id != null && c.item == null)) {
        return SingleChildScrollView(
          child: DeskPage(
            reading: true,
            title: t(
              'Frais ou action indisponibles',
              'Fee or action unavailable',
            ),
            body: DeskGroup([
              TextButton(onPressed: c.close, child: Text(t('Retour', 'Back'))),
            ]),
          ),
        );
      }
      final fee = c.item;
      final items = c.matched;
      return StaffLayers(
        panel: fee == null ? null : _Detail(fee, key: ValueKey(fee)),
        onClose: () => c.view(null),
        dialog: editor,
        onCancel: c.close,
        wide: c.assigning,
        child: SingleChildScrollView(
          key: const PageStorageKey('fees'),
          controller: c.scroll,
          child: DeskPage(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [
                DeskCollectionToolbar(
                  resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                  reset: c.additionalFilterCount > 0
                      ? () => c.filter(stage: 'all', kind: 'all')
                      : null,
                  primary: c.manage
                      ? FilledButton.icon(
                          icon: const Icon(Icons.add, size: Desk.icon),
                          onPressed: () => c.view(null, FeeAction.create),
                          label: Text(context.labels.action(FeeAction.create)),
                        )
                      : null,
                  search: DeskSearchField(
                    field: c.search,
                    label: t('Rechercher des frais', 'Search fees'),
                    onChanged: c.type,
                    submit: c.submit,
                  ),

                  filter: DeskFilterMenu(
                    label: t('Filtrer', 'Filter'),
                    active: c.additionalFilterCount,
                    children: [
                      DeskFilterChoice(
                        label: t('Catégorie', 'Category'),
                        value: c.category,
                        values: {
                          'all': t('Tout', 'All'),
                          for (final k in categories)
                            k: context.labels.label(k),
                        },
                        onChanged: (value) => c.filter(kind: value),
                      ),
                      DeskFilterChoice(
                        label: t('Statut', 'Status'),
                        value: c.status,
                        values: {
                          'all': t('Tout', 'All'),
                          for (final k in statuses) k: context.labels.label(k),
                        },
                        onChanged: (value) => c.filter(stage: value),
                      ),
                    ],
                  ),
                  summary: items.length == 1
                      ? t('1 résultat', '1 result')
                      : t(
                          '${items.length} résultats',
                          '${items.length} results',
                        ),
                  menu: DeskCollectionMenu(
                    commands: {
                      t('Actualiser', 'Refresh'): c.refresh,
                      if (items.isNotEmpty)
                        t('Exporter en CSV', 'Export CSV'): c.export,
                    },
                    label: t('Actions du tableau', 'Table actions'),
                  ),
                ),
                if (c.payments) const _Overview(null),
                if (items.isEmpty)
                  Text(
                    c.filtered
                        ? t('Aucun résultat.', 'No matching fees.')
                        : t(
                            'Aucun frais pour cette année.',
                            'No fees this year.',
                          ),
                  )
                else
                  _FeeList(items),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, this.value, this.values, this.select);
  final String label, value;
  final List<String> values;
  final ValueChanged<String>? select;
  @override
  Widget build(BuildContext context) {
    final l = context.labels;
    return DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final key in values)
          DropdownMenuItem(
            value: key,
            child: Text(l.label(key), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: select == null
          ? null
          : (next) {
              if (next != null) select!(next);
            },
    );
  }
}

class _Overview extends LScopedView<FinanceSummaryController> {
  const _Overview(this.id);
  final String? id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => FinanceSummaryController(scope.find<FeesController>(), id));
  }

  @override
  Widget buildView(BuildContext context, FinanceSummaryController controller) {
    final l = context.labels;
    final t = l.t;
    return result(context, controller, (row) {
      final currency = controller.page.service.currency;
      final series = [
        ('netBilled', t('Facturé', 'Billed'), l.count(row['studentsAssigned'])),
        ('applied', t('Paiements affectés', 'Applied payments'), null),
        ('outstanding', t('Solde dû', 'Outstanding'), null),
        ('overdue', t('En retard', 'Overdue'), l.count(row['overdueStudents'])),
      ];
      return LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final width = box.maxWidth / scale;
          final columns = width >= Desk.split
              ? 4
              : width >= Desk.facet + Desk.column
              ? 2
              : 1;
          return Wrap(
            spacing: Desk.inset,
            runSpacing: Desk.group,
            children: [
              for (final (key, title, count) in series)
                SizedBox(
                  width: (box.maxWidth - Desk.inset * (columns - 1)) / columns,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.micro,
                    children: [
                      Text(
                        [title, ?count].join(' · '),
                        style: context.type.bodySmall?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      _amount(
                        context,
                        currency.format(row[key], l.language),
                        metric: true,
                        alert: key == 'overdue' && row[key] > 0,
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      );
    });
  }
}

class _FeeList extends LView<FeesController> {
  const _FeeList(this.items);
  final List<Fee> items;
  @override
  Widget buildView(BuildContext context, FeesController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final n = items.length;
    final limit = c.limit;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = Desk.showGrid(
          box.maxWidth,
          6,
          MediaQuery.textScalerOf(context),
        );
        Widget row(Fee? f) {
          final title = f?.name ?? t('Nom', 'Name');
          final category = f == null
              ? t('Catégorie', 'Category')
              : l.label(f.category);
          final mode = f == null
              ? t('Facturation', 'Billing')
              : l.label(f.mode);
          final amount = f == null
              ? Text(t('Montant', 'Amount'))
              : _amount(context, f.currency.format(f.price, l.language));
          final status = f == null ? t('Statut', 'Status') : l.status(f.status);
          final name = Text(
            title,
            style: f == null ? null : context.type.titleSmall,
          );
          final main = wide
              ? Row(
                  spacing: Desk.inset,
                  children: [
                    Expanded(flex: 4, child: name),
                    Expanded(flex: 2, child: Text(category)),
                    Expanded(flex: 2, child: Text(status)),
                    Expanded(flex: 2, child: Text(mode)),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: amount,
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Desk.micro,
                  children: [
                    name,
                    Text(
                      [
                        if (category != title) category,
                        status,
                        mode,
                      ].join(' · '),
                      style: context.type.bodySmall,
                    ),
                    amount,
                  ],
                );
          return Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: f == null ? null : () => c.view(f),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: f == null ? Desk.tableHead : Desk.row,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: Desk.related,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: main,
                      ),
                    ),
                  ),
                ),
              ),
              if (f == null)
                const SizedBox(width: Desk.target)
              else if (c.manage)
                SizedBox(
                  width: Desk.target,
                  child: PopupMenuButton<FeeAction>(
                    tooltip: t('Actions pour $title', 'Actions for $title'),
                    icon: const Icon(Icons.more_horiz, size: Desk.icon),
                    itemBuilder: (_) => [
                      for (final action in f.actions)
                        PopupMenuItem(
                          value: action,
                          child: Text(l.action(action)),
                        ),
                    ],
                    onSelected: (action) => c.view(f, action),
                  ),
                )
              else
                IconButton(
                  tooltip: t('Ouvrir $title', 'Open $title'),
                  onPressed: () => c.view(f),
                  icon: const Icon(Icons.chevron_right, size: Desk.icon),
                ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              DefaultTextStyle(
                style: context.type.labelMedium!.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
                child: row(null),
              ),
            const Divider(height: 1),
            for (final item in items.take(limit)) ...[
              row(item),
              const Divider(height: 1),
            ],
            if (n > limit)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: c.more,
                  child: Text(t('Afficher la suite', 'Show more')),
                ),
              ),
          ],
        );
      },
    );
  }
}
