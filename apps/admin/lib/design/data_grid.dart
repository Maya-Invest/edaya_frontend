import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_core/theme.dart';
import 'foundations.dart';

/// Default grid for a bounded page. The host owns authorized rows, stable
/// column keys, typed sorting, stored widths, pagination and compact records.
class DeskDataGrid extends StatelessWidget {
  const DeskDataGrid({
    super.key,
    required this.source,
    required this.columns,
    this.detailed = false,
    this.onResize,
    this.frozenColumns = 1,
    this.sortable = true,
  });

  final DataGridSource source;
  final List<GridColumn> columns;
  final bool detailed, sortable;
  final int frozenColumns;
  final ColumnResizeUpdateCallback? onResize;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(14) / 14,
    );
    return SfDataGridTheme(
      data: SfDataGridThemeData(
        headerColor: c.surfaceContainerLow,
        gridLineColor: c.outlineVariant,
        gridLineStrokeWidth: 1,
        frozenPaneElevation: 0,
        frozenPaneLineWidth: 0,
        frozenPaneLineColor: Colors.transparent,
        headerHoverColor: c.primary.withValues(alpha: .06),
        rowHoverColor: c.primary.withValues(alpha: .035),
        selectionColor: c.selectionFill,
        sortIconColor: c.onSurfaceVariant,
      ),
      child: SfDataGrid(
        key: const PageStorageKey('grid'),
        source: source,
        columns: columns,
        shrinkWrapRows: true,
        verticalScrollPhysics: const NeverScrollableScrollPhysics(),
        gridLinesVisibility: GridLinesVisibility.horizontal,
        headerGridLinesVisibility: GridLinesVisibility.horizontal,
        headerRowHeight: Desk.tableHead * scale,
        rowHeight: (detailed ? Desk.detailedRow : Desk.row) * scale,
        selectionMode: SelectionMode.single,
        navigationMode: GridNavigationMode.cell,
        frozenColumnsCount: frozenColumns,
        showColumnHeaderIconOnHover: true,
        allowSorting: sortable,
        allowTriStateSorting: sortable,
        allowColumnsResizing: onResize != null,
        columnResizeMode: ColumnResizeMode.onResizeEnd,
        onColumnResizeUpdate: onResize,
      ),
    );
  }
}
