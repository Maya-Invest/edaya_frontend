import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/fees/fee.dart';
import 'package:edaya_staff/features/fees/fee_assignment.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'billing_controller.dart';
import 'billing_labels.dart';
import 'billing_service.dart';
import 'charge_controller.dart';
import 'charge_activity.dart';
import 'charge_action_form.dart';
import 'payment_form.dart';

part 'charge_page.dart';

class BillingPage extends LScopedView<BillingController> {
  const BillingPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => BillingController(scope.find<AppShellController>()));
  }

  @override
  Widget buildView(BuildContext context, BillingController controller) {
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
    if (c.assigning && c.canAssign) {
      return FeeAssignment(c.data!.fees, cancel: c.close, done: c.assigned);
    }
    if (c.id case final id?) return _ChargePage(id, key: ValueKey(id));
    final issue = switch (c.issue) {
      BillingIssue.more => t(
        'Chargement interrompu. Réessayez.',
        'Could not load more invoices. Try again.',
      ),
      BillingIssue.export => t(
        'Exportation impossible. Réessayez.',
        'Export failed. Try again.',
      ),
      BillingIssue.reminders => t(
        'Résultat non confirmé. Réessayez.',
        'Request not confirmed. Try again.',
      ),
      BillingIssue.empty => t(
        'Aucun retard pour ces filtres.',
        'No overdue items match these filters.',
      ),
      null => null,
    };
    return SingleChildScrollView(
      key: const PageStorageKey('billing'),
      controller: c.scroll,
      child: DeskPage(
        title: t('Facturation', 'Billing'),
        refresh: IconButton(
          tooltip: t('Actualiser', 'Refresh'),
          onPressed: c.busy ? null : c.refresh,
          icon: const Icon(Icons.refresh, size: Desk.icon),
        ),
        primary: c.canAssign
            ? FilledButton.icon(
                onPressed: c.busy ? null : c.assign,
                icon: const Icon(Icons.add, size: Desk.icon),
                label: Text(t('Attribuer des frais', 'Assign fee')),
              )
            : null,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (c.assigning && c.data != null)
              DeskGroup([
                Text(t('Attribution indisponible.', 'Assignment unavailable.')),
                TextButton(
                  onPressed: c.close,
                  child: Text(t('Retour', 'Back')),
                ),
              ]),
            const _Filters(),
            if (c.busy) const LinearProgressIndicator(),
            if (c.recipients > 0)
              DeskPanel(
                children: [
                  Text(
                    t(
                      'Créer des documents de relance pour ${c.recipients} comptes en retard ? Aucun message ne sera envoyé.',
                      'Prepare reminder documents for ${c.recipients} overdue accounts? No message will be sent.',
                    ),
                  ),
                  DeskGroup([
                    TextButton(
                      onPressed: c.busy ? null : c.dismiss,
                      child: Text(t('Annuler', 'Cancel')),
                    ),
                    FilledButton(
                      onPressed: c.busy ? null : c.confirm,
                      child: Text(t('Créer les documents', 'Create documents')),
                    ),
                  ]),
                ],
              ),
            if (c.issued case final r?)
              Semantics(
                liveRegion: true,
                child: Text(
                  t(
                    '${r.issued} demandes acceptées · ${r.denied} refusées',
                    '${r.issued} requested · ${r.denied} declined',
                  ),
                ),
              ),
            if (issue != null) Semantics(liveRegion: true, child: Text(issue)),
            result(context, c, (data) => _List(data.charges)),
          ],
        ),
      ),
    );
  }
}

class _Filters extends LView<BillingController> {
  const _Filters();
  @override
  Widget buildView(BuildContext context, BillingController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    Widget choice(String key, String label, Map<String, String> options) {
      final current = c.value(key);
      return SizedBox(
        width: Desk.facet,
        child: DropdownButtonFormField<String>(
          key: ValueKey((key, current)),
          isExpanded: true,
          initialValue: current,
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem(value: '', child: Text(t('Tout', 'All'))),
            if (current.isNotEmpty && !options.containsKey(current))
              DropdownMenuItem(
                value: current,
                child: Text(t('Indisponible', 'Unavailable')),
              ),
            for (final e in options.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: c.busy ? null : (value) => c.filter({key: value}),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        DeskGroup([
          SizedBox(
            width: Desk.search,
            child: DeskSearchField(
              field: c.search,
              label: t('Élève ou frais', 'Student or fee'),
              onChanged: c.type,
              submit: c.submit,
            ),
          ),
          OutlinedButton.icon(
            onPressed: c.toggle,
            icon: const Icon(Icons.tune, size: Desk.icon),
            label: Text(
              [
                t('Filtres', 'Filters'),
                if (c.count > 0) '(${c.count})',
              ].join(' '),
            ),
          ),
          if (c.count > 0)
            TextButton(
              onPressed: c.busy ? null : c.reset,
              child: Text(t('Réinitialiser', 'Reset')),
            ),
          IconButton(
            tooltip: t('Exporter en CSV', 'Export CSV'),
            onPressed: c.busy || c.data == null ? null : c.export,
            icon: const Icon(Icons.download_outlined, size: Desk.icon),
          ),
          TextButton.icon(
            onPressed: c.busy || c.data == null || c.recipients > 0
                ? null
                : () => c.prepare(l.language),
            icon: const Icon(Icons.description_outlined, size: Desk.icon),
            label: Text(t('Documents de relance', 'Reminder documents')),
          ),
        ]),
        if (c.expanded)
          DeskGroup([
            if (c.classes.isNotEmpty || c.value('class').isNotEmpty)
              choice('class', t('Classe', 'Class'), c.classes),
            choice('fee', l.bill('label'), {
              for (final fee in c.data?.fees ?? <Fee>[]) fee.id: fee.name,
            }),
            choice('status', l.bill('status'), {
              for (final key in invoiceStatuses) key: l.bill(key),
            }),
            choice('due', l.bill('due'), {
              for (final key in dueGroups) key: l.bill(key),
            }),
            for (final (field, label) in [
              (c.start, t('Échéance à partir du', 'Due from')),
              (c.end, t('Échéance jusqu’au', 'Due through')),
            ])
              SizedBox(
                width: Desk.facet,
                child: TextField(
                  controller: field,
                  readOnly: c.busy,
                  decoration: InputDecoration(
                    labelText: label,
                    hintText: t('AAAA-MM-JJ', 'YYYY-MM-DD'),
                  ),
                  onSubmitted: (_) => c.dates(),
                ),
              ),
            TextButton(
              onPressed: c.busy ? null : c.dates,
              child: Text(t('Appliquer les dates', 'Apply dates')),
            ),
          ]),
        if (c.invalid)
          Text(
            t(
              'Dates invalides. Utilisez AAAA-MM-JJ dans l’ordre chronologique.',
              'Enter valid YYYY-MM-DD dates in chronological order.',
            ),
            style: TextStyle(color: context.colors.error),
          ),
      ],
    );
  }
}

class _List extends LView<BillingController> {
  const _List(this.data);
  final Charges data;
  @override
  Widget buildView(BuildContext context, BillingController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final money = c.service.fees.currency;
    final n = data.total;
    final busy = c.busy;
    final hasMore = c.hasMore;
    if (n == 0) return Text(t('Aucune facture.', 'No invoices found.'));
    final caption = n == 1
        ? t('1 facture', '1 invoice')
        : t('$n factures', '$n invoices');
    String amount(Json row, String field) =>
        money.formatNumber(row[field], l.language);
    final sort = c.value('sort');
    final direction = c.value('direction') == 'asc'
        ? Icons.arrow_upward
        : Icons.arrow_downward;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = Desk.showGrid(
          box.maxWidth,
          7,
          MediaQuery.textScalerOf(context),
        );
        Widget line(Json? row) {
          final columns = row == null
              ? <String, String>{}
              : <String, String>{
                  'student': row['studentName'] ?? row['studentId'],
                  'label': row['label'],
                  'status': l.bill(row['status']),
                  'dueDate': l.date(row['dueDate']),
                  'net': amount(row, 'netAmount'),
                  'applied': amount(row, 'allocatedAmount'),
                  'remaining': amount(row, 'remaining'),
                };
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.micro,
              children: [
                Text(columns['student']!, style: context.type.titleMedium),
                Text(
                  [
                    columns['label'],
                    columns['status'],
                    columns['dueDate'],
                  ].join(' · '),
                ),
                DeskGroup([
                  for (final key in ['net', 'applied', 'remaining'])
                    Text(
                      '${l.bill(key)} ${columns[key]}',
                      style: key == 'remaining'
                          ? context.type.titleSmall
                          : context.type.bodySmall,
                    ),
                ]),
              ],
            );
          }
          return Row(
            spacing: Desk.inset,
            children: [
              for (final key in invoiceSorts) ...[
                if (key == 'dueDate') const SizedBox(width: Desk.micro),
                Expanded(
                  flex: key == 'student'
                      ? 4
                      : key == 'label' || key == 'dueDate'
                      ? 3
                      : 2,
                  child: Align(
                    alignment: ['net', 'applied', 'remaining'].contains(key)
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: row == null
                        ? InkWell(
                            onTap: () => c.sort(key),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: Desk.tableHead,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      l.bill(key),
                                      style: context.type.labelMedium,
                                    ),
                                  ),
                                  if (key == sort)
                                    Icon(direction, size: Desk.icon),
                                ],
                              ),
                            ),
                          )
                        : Text(
                            columns[key]!,
                            style: context.type.bodyMedium?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color:
                                  key == 'status' && row['status'] == 'overdue'
                                  ? context.colors.error
                                  : null,
                              fontWeight: key == 'student' || key == 'remaining'
                                  ? FontWeight.w600
                                  : null,
                            ),
                          ),
                  ),
                ),
              ],
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DeskGroup([
              Text(
                '$caption · ${money.currency}',
                style: context.type.labelMedium,
              ),
              if (!wide)
                PopupMenuButton<String>(
                  tooltip: t('Trier', 'Sort'),
                  onSelected: c.sort,
                  itemBuilder: (_) => [
                    for (final key in invoiceSorts)
                      PopupMenuItem(value: key, child: Text(l.bill(key))),
                  ],
                  child: DeskGroup([
                    Text(l.bill(sort)),
                    Icon(direction, size: Desk.icon),
                  ]),
                ),
            ]),
            if (wide) line(null),
            const Divider(height: 1),
            for (final row in data.rows) ...[
              InkWell(
                onTap: () => c.view(row['id']),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Desk.row),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Desk.related),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: line(row),
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
            if (hasMore)
              TextButton(
                onPressed: busy ? null : c.more,
                child: Text(t('Afficher la suite', 'Show more')),
              ),
          ],
        );
      },
    );
  }
}
