import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/billing/entry_form.dart';
import 'package:edaya_staff/features/billing/payment_form.dart';
import 'package:edaya_staff/features/fees/fee.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'ledger_controller.dart';
import 'ledger_service.dart';

part 'ledger_forms.dart';

extension _PaymentLabels on StaffLabels {
  String ledgerStatus(String key) => switch (key) {
    'recorded' => t('Enregistré', 'Recorded'),
    'reversed' => t('Extourné', 'Reversed'),
    _ => key,
  };
  String day(String date) => SchoolDates.displayDate(Fee.day(date), language);
  String get record => t('Enregistrer un paiement', 'Record payment');
  String get refund => t('Rembourser', 'Refund');
  String get reverse => t('Extourner', 'Reverse payment');
}

class LedgerPage extends LScopedView<LedgerController> {
  const LedgerPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => LedgerController(scope.find<AppShellController>()));
  }

  @override
  Widget buildView(BuildContext context, LedgerController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final mode = c.action;
    if (!c.canLoad) {
      return Center(
        child: Text(
          work.yearId == null
              ? t('Aucune année scolaire.', 'No school year.')
              : t('Accès refusé.', 'Access denied.'),
        ),
      );
    }
    if (mode != null && c.allowed(mode)) {
      if (mode == LedgerAction.reverse && c.target.isNotEmpty) {
        return _Reverse(c.target, key: ValueKey(c.target));
      }
      if (mode != LedgerAction.reverse) {
        return _Payee(mode, key: ValueKey(mode));
      }
    }
    final notice = switch (c.notice) {
      LedgerNotice.more => t(
        'Chargement interrompu. Réessayez.',
        'Could not load more payments. Try again.',
      ),
      LedgerNotice.export => t(
        'Exportation impossible. Réessayez.',
        'Export failed. Try again.',
      ),
      LedgerNotice.document => t(
        'Demande non confirmée. Réessayez.',
        'Document request not confirmed. Try again.',
      ),
      LedgerNotice.requested => t('Document demandé.', 'Document requested.'),
      null => null,
    };
    return SingleChildScrollView(
      controller: c.scroll,
      key: const PageStorageKey('payments'),
      child: DeskPage(
        title: t('Paiements', 'Payments'),
        refresh: IconButton(
          onPressed: c.busy ? null : c.refresh,
          tooltip: t('Actualiser', 'Refresh'),
          icon: const Icon(Icons.refresh, size: Desk.icon),
        ),
        primary: DeskGroup([
          if (c.allowed(LedgerAction.refund))
            OutlinedButton(
              onPressed: c.busy ? null : () => c.open(LedgerAction.refund),
              child: Text(l.refund),
            ),
          if (c.allowed(LedgerAction.payment))
            FilledButton.icon(
              onPressed: c.busy ? null : () => c.open(LedgerAction.payment),
              icon: const Icon(Icons.add, size: Desk.icon),
              label: Text(l.record),
            ),
        ]),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (mode != null)
              DeskGroup([
                Text(
                  t(
                    'Cette opération est indisponible.',
                    'This action is unavailable.',
                  ),
                ),
                TextButton(
                  onPressed: c.close,
                  child: Text(t('Retour', 'Back')),
                ),
              ]),
            const _Search(),
            if (c.busy) const LinearProgressIndicator(),
            if (notice != null)
              Semantics(liveRegion: true, child: Text(notice)),
            result(context, c, (data) => _Ledger(data)),
          ],
        ),
      ),
    );
  }
}

class _Search extends LView<LedgerController> {
  const _Search();
  @override
  Widget buildView(BuildContext context, LedgerController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    Widget filter(String key, String label, Map<String, String> items) {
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
            if (current.isNotEmpty && !items.containsKey(current))
              DropdownMenuItem(
                value: current,
                child: Text(t('Indisponible', 'Unavailable')),
              ),
            for (final e in items.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: c.busy ? null : (v) => c.filter({key: v}),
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
              label: t('Élève ou référence', 'Student or reference'),
              onChanged: c.type,
              submit: c.submit,
            ),
          ),
          OutlinedButton.icon(
            onPressed: c.toggleFilters,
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
        ]),
        if (c.filters)
          DeskGroup([
            if (c.classes.isNotEmpty || c.value('class').isNotEmpty)
              filter('class', t('Classe', 'Class'), c.classes),
            filter('status', t('Statut', 'Status'), {
              for (final key in ['recorded', 'reversed'])
                key: l.ledgerStatus(key),
            }),
          ]),
      ],
    );
  }
}

class _Ledger extends LView<LedgerController> {
  const _Ledger(this.data);
  final LedgerPageData data;
  @override
  Widget buildView(BuildContext context, LedgerController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final money = c.service.fees.currency;
    if (data.total == 0) {
      return Text(t('Aucun paiement.', 'No payments found.'));
    }
    final expanded = c.expanded;
    final more = c.hasMore;
    final busy = c.busy;
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= MediaQuery.textScalerOf(context).scale(810);
        Widget wideRow(List<Widget> values) => Row(
          spacing: Desk.inset,
          children: [
            for (final (index, cell) in values.indexed)
              Expanded(
                flex: const [3, 5, 4, 3, 3][index],
                child: Align(
                  alignment: index == 3
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: cell,
                ),
              ),
          ],
        );
        Widget item(Json row) {
          final id = row['id'] as String;
          final kind = row['kind'] == 'receipt'
              ? t('Encaissement', 'Receipt')
              : t('Remboursement', 'Refund');
          final date = l.day(row['paymentDate']);
          final method = l.paymentMethod(row['method']);
          final name = Text(
            row['studentName'] ?? row['studentId'],
            style: context.type.titleSmall,
          );
          final amount = Text(
            wide
                ? money.formatNumber(row['amount'], l.language)
                : money.format(row['amount'], l.language),
            style: context.type.titleSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
          final status = l.ledgerStatus(row['status']);
          final open = expanded.contains(id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => c.toggle(id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                  child: Row(
                    spacing: Desk.related,
                    children: [
                      Expanded(
                        child: wide
                            ? wideRow([
                                Text(date),
                                name,
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(kind),
                                    Text(method, style: context.type.bodySmall),
                                  ],
                                ),
                                amount,
                                Text(status),
                              ])
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: Desk.micro,
                                children: [
                                  name,
                                  Text(
                                    '$date · $kind · $method',
                                    style: context.type.bodySmall,
                                  ),
                                  DeskGroup([amount, Text(status)]),
                                ],
                              ),
                      ),
                      Icon(
                        open ? Icons.expand_less : Icons.expand_more,
                        size: Desk.icon,
                      ),
                    ],
                  ),
                ),
              ),
              if (open) _Details(row),
              const Divider(height: 1),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                t('${data.total} opérations', '${data.total} transactions'),
                if (wide) money.currency,
              ].join(' · '),
              style: context.type.labelMedium,
            ),
            if (wide)
              Padding(
                padding: const EdgeInsets.only(
                  top: Desk.inset,
                  bottom: Desk.related,
                  right: Desk.related + Desk.icon,
                ),
                child: wideRow([
                  for (final label in [
                    'Date',
                    t('Élève', 'Student'),
                    t('Nature', 'Type'),
                    t('Montant', 'Amount'),
                    t('Statut', 'Status'),
                  ])
                    Text(label, style: context.type.labelMedium),
                ]),
              ),
            const Divider(height: 1),
            for (final row in data.rows) item(row),
            if (more)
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

class _Details extends LView<LedgerController> {
  const _Details(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, LedgerController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    return Padding(
      padding: const EdgeInsets.only(bottom: Desk.inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          for (final (key, label) in [
            ('reference', t('Référence', 'Reference')),
            ('notes', 'Notes'),
            ('reversesPaymentId', t('Paiement initial', 'Original payment')),
            ('reversedByPaymentId', t('Extourne', 'Reversing payment')),
            ('reversedAt', t('Extourné le', 'Reversed on')),
            ('recordedById', t('Enregistré par', 'Recorded by')),
            ('reversedById', t('Extourné par', 'Reversed by')),
          ])
            if (row[key] != null) entryLine(context, label, row[key]),
          DeskGroup([
            for (final key in c.documents(row))
              OutlinedButton.icon(
                onPressed: c.busy || c.requested(row, key)
                    ? null
                    : () => c.issue(row, key, l.language),
                icon: Icon(
                  c.requested(row, key)
                      ? Icons.check
                      : Icons.picture_as_pdf_outlined,
                  size: Desk.icon,
                ),
                label: Text(
                  key == 'receipt.v1'
                      ? t('Reçu', 'Receipt PDF')
                      : t('Quittance', 'Settlement PDF'),
                ),
              ),
            if (c.service.canReverse(row))
              TextButton(
                onPressed: c.busy
                    ? null
                    : () => c.open(LedgerAction.reverse, row),
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.error,
                ),
                child: Text(l.reverse),
              ),
          ]),
        ],
      ),
    );
  }
}
