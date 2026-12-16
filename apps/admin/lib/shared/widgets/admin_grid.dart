import '../../design/edaya.dart';

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

import '../../session.dart';

/// Only the current, authorized page is passed to the grid. Server paging and
/// filter state remain owned by the route, including notification nextOffset.
class AdminGrid extends StatefulWidget {
  const AdminGrid({
    super.key,
    required this.tools,
    this.expandedTools,
    required this.columns,
    required this.records,
    required this.cells,
    required this.sortValues,
    required this.paged,
    required this.session,
  });
  final Widget? tools, expandedTools;
  final List<DeskColumn> columns;
  final List<Json> records;
  final List<Widget> Function(Json) cells;
  final List<Object?> Function(Json) sortValues;
  final bool paged;
  final AdminSession session;

  @override
  State<AdminGrid> createState() => _AdminGridState();
}

class _AdminGridState extends State<AdminGrid> {
  late final source = _PageSource(widget);
  final widths = <int, double>{};
  final hidden = <int>{};

  @override
  void dispose() {
    source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.session.t;
    final columns = widget.columns;
    final last =
        columns.length - (columns.last.$2 == DeskField.actions ? 1 : 0);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskToolbar(
          controls: widget.tools ?? const SizedBox.shrink(),
          trailing: PopupMenuButton<int>(
            tooltip: t('Columns', 'Colonnes'),
            onSelected: (index) => setState(() {
              if (index == -1) {
                widths.clear();
                hidden.clear();
              } else if (!hidden.remove(index)) {
                hidden.add(index);
              }
            }),
            itemBuilder: (_) => [
              for (var i = 1; i < last; i++)
                CheckedPopupMenuItem(
                  value: i,
                  checked: !hidden.contains(i),
                  child: Text(columns[i].$1),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: -1,
                child: Text(t('Reset columns', 'Réinitialiser les colonnes')),
              ),
            ],
            child: ExcludeSemantics(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: Desk.inset,
                  vertical: Desk.related,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: c.outlineVariant),
                  borderRadius: BorderRadius.circular(Desk.controlRadius),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.view_column_outlined,
                      size: Desk.icon,
                      color: c.onSurfaceVariant,
                    ),
                    const SizedBox(width: Desk.related),
                    Text(
                      t('Columns', 'Colonnes'),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ?widget.expandedTools,
        const SizedBox(height: Desk.related),
        LayoutBuilder(
          builder: (context, box) => DeskDataGrid.directory(
            layout: DeskGridLayout(
              columns,
              box.maxWidth,
              MediaQuery.textScalerOf(context),
              hidden: hidden,
            ),
            source: source,
            resized: widths,
            onResize: (details) {
              setState(
                () => widths[int.parse(details.column.columnName)] =
                    details.width,
              );
              return true;
            },
          ),
        ),
        DeskGridSummary(
          resultSummary(widget.session, widget.records.length, widget.paged),
        ),
      ],
    );
  }
}

String resultSummary(AdminSession session, int count, bool paged) {
  final t = session.t;
  final total = count == 1
      ? t('1 record', '1 résultat')
      : t('$count records', '$count résultats');
  if (!paged) return total;
  return t(
    '$total · Sorting applies to this page only',
    '$total · Le tri s’applique à cette page uniquement',
  );
}

// Each data row keeps its own controls when the grid reorders it. Never use
// the visible row index to decide which record an action should mutate.
class _PageSource extends DataGridSource {
  final List<DeskColumn> columns;
  late final bool detailed = columns.any((c) => c.$2.detailed);
  _PageSource(AdminGrid grid) : columns = grid.columns {
    final actions = columns.last.$2 == DeskField.actions;
    for (final record in grid.records) {
      final values = grid.sortValues(record);
      final cells = grid.cells(record);
      assert(values.length + (actions ? 1 : 0) == columns.length);
      assert(cells.length == columns.length);
      final row = DataGridRow(
        cells: [
          for (final (i, value) in values.indexed)
            DataGridCell(columnName: '$i', value: value),
          if (actions)
            DataGridCell(columnName: '${values.length}', value: null),
        ],
      );
      rows.add(row);
      _content[row] = cells;
    }
  }
  final _content = <DataGridRow, List<Widget>>{};
  @override
  final rows = <DataGridRow>[];

  @override
  DataGridRowAdapter buildRow(DataGridRow row) => DataGridRowAdapter(
    key: ObjectKey(row),
    cells: [
      for (final (index, cell) in _content[row]!.indexed)
        DeskGridCell(
          field: columns[index].$2,
          identity: index == 0,
          detailed: detailed,
          child: cell,
        ),
    ],
  );
}
