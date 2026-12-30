import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../ui/controls.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';

/// The shared list page: heading, filters, rows, paging and one panel.
///
/// A feature supplies its columns and what the panel shows. Loading, refresh,
/// empty, failure and missing-record states behave the same everywhere.
class ListingBench<T> extends StatelessWidget {
  const ListingBench({
    super.key,
    required this.controller,
    required this.title,
    required this.columns,
    required this.labelOf,
    required this.emptyTitle,
    required this.panel,
    this.description,
    this.actions,
    this.filters,
    this.leading,
    this.emptyDetail,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyAction,
    this.groupOf,
    this.panelWidth = 456,
    this.detached,
    this.intro,
  });

  final ListingController<T> controller;
  final String title, emptyTitle;
  final String? description, emptyDetail;
  final IconData emptyIcon;
  final Widget? emptyAction;
  final List<Widget> Function(BuildContext context, ListPage<T>? page)? actions;
  final List<Widget> Function(BuildContext context)? filters;
  final List<Col<T>> columns;
  final Widget Function(BuildContext context, T item)? leading;
  final String Function(T item) labelOf;
  final String Function(T item)? groupOf;
  final double panelWidth;

  /// Shows a linked record that is not among the loaded rows.
  final Widget Function(BuildContext context, String id)? detached;

  /// Sits between the filters and the rows.
  final Widget? Function(BuildContext context, ListPage<T>? page)? intro;

  /// The open panel. [selected] is null while creating.
  final Widget? Function(BuildContext context, T? selected, String? action) panel;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final status = controller.rows();
    final page = status.lastValue;
    final id = controller.selectedId;
    final action = controller.action;
    final selected = controller.selected;
    final loading = status.isWaiting;

    Widget? side;
    if (action != null || selected != null) {
      side = panel(context, selected, action);
    } else if (id != null && detached != null) {
      side = detached!(context, id);
    } else if (id != null) {
      side = Inspector(
        title: context.t('Record', 'Fiche'),
        onClose: controller.close,
        child: loading && page == null
            ? const LoadingState()
            : Notice(
                context.t(
                  'This record is not on the current page. It may have changed, or your filters may hide it.',
                  'Cet élément n’est pas sur la page actuelle. Il a peut-être changé ou vos filtres le masquent.',
                ),
                tone: Tone.warn,
              ),
      );
    }

    final Widget body;
    if (status case LxError(:final error)) {
      body = FailedState(message: describeError(error, context.t), retry: controller.refresh);
    } else if (page == null) {
      body = const LoadingState();
    } else if (page.items.isEmpty) {
      body = controller.filtered || page.offset > 0
          ? EmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: context.t('Nothing matches these filters', 'Aucun résultat avec ces filtres'),
              action: OutlinedButton(
                onPressed: controller.clearFilters,
                child: Text(context.t('Clear filters', 'Effacer les filtres')),
              ),
            )
          : EmptyState(
              icon: emptyIcon,
              title: emptyTitle,
              detail: emptyDetail,
              action: emptyAction,
            );
    } else {
      body = RecordList<T>(
        items: page.items,
        columns: columns,
        idOf: controller.idOf,
        labelOf: labelOf,
        leading: leading,
        groupOf: groupOf,
        selectedId: id,
        dimmed: loading,
        onOpen: controller.open,
      );
    }

    final banner = intro?.call(context, page);
    return Workbench(
      title: title,
      count: page?.total == null ? null : context.lang.number(page!.total!),
      description: description,
      panelWidth: panelWidth,
      actions: [
        IconButton(
          tooltip: context.t('Refresh', 'Actualiser'),
          onPressed: loading ? null : controller.refresh,
          icon: const Icon(Icons.refresh),
        ),
        ...?actions?.call(context, page),
      ],
      filters: [
        ...?filters?.call(context),
        if (controller.filtered)
          TextButton(
            onPressed: controller.clearFilters,
            child: Text(context.t('Clear filters', 'Effacer les filtres')),
          ),
      ],
      body: banner == null
          ? body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                banner,
                const SizedBox(height: Gap.md),
                Expanded(child: body),
              ],
            ),
      footer: page == null || (page.offset == 0 && !page.more)
          ? null
          : Pager(
              offset: page.offset,
              count: page.items.length,
              total: page.total,
              onPrevious: page.offset == 0 || loading ? null : () => controller.previous(page),
              onNext: !page.more || loading ? null : () => controller.next(page),
            ),
      panel: side,
      onClosePanel: action != null ? null : controller.close,
    );
  });
}

/// A small heading row above the icon-and-text entries of a panel.
class PanelLink extends StatelessWidget {
  const PanelLink({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(Corner.control),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: Row(
          children: [
            Icon(icon, size: 19, color: context.ed.primary),
            const SizedBox(width: Gap.md),
            Expanded(child: Text(label, style: context.type.labelMedium)),
            Icon(Icons.arrow_forward, size: 16, color: context.ed.muted),
          ],
        ),
      ),
    ),
  );
}
