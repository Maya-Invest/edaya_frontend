import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_core/theme.dart';
import 'foundations.dart';

/// The layout follows the kinds of values shown, independent of the rows
/// returned by a query. Widths include both insets and the reserved sort icon.
enum DeskField {
  identity(160),
  person(212),
  detail(170, detailed: true),
  text(116),
  identifier(182),
  status(116),
  pairedStatus(176, detailed: true),
  timedStatus(148, detailed: true),
  timestamp(124, detailed: true),
  number(128),
  actions(Desk.actions);

  const DeskField(this.minimum, {this.detailed = false});
  final double minimum;
  final bool detailed;
}

typedef DeskColumn = (String, DeskField);

/// Use the same minimum widths to choose a layout and to constrain resizing.
class DeskGridLayout {
  DeskGridLayout(this.fields, this.width, this.scaler, {this.hidden = const {}})
    : assert(fields.isNotEmpty && !hidden.contains(0));

  final List<DeskColumn> fields;
  final double width;
  final TextScaler scaler;
  final Set<int> hidden;
  bool get detailed => fields.any((c) => c.$2.detailed);
  double get _scale => math.max(1, scaler.scale(14) / 14);
  double minimum(int i) => fields[i].$2.minimum * _scale;
  double get _required => fields.indexed.fold<double>(
    0,
    (sum, entry) => sum + (hidden.contains(entry.$1) ? 0 : minimum(entry.$1)),
  );

  bool get fits =>
      Desk.showGrid(width, fields.length - hidden.length, scaler) &&
      width >= _required;

  List<double> get widths {
    final actions = fields.last.$2 == DeskField.actions;
    final count = fields.length - hidden.length - (actions ? 1 : 0);
    final available = width - (actions ? minimum(fields.length - 1) : 0);
    final spare = math.max(0.0, width - _required);
    final first = count == 1 ? width / 2 : available * .42;
    final extra = (first - minimum(0)).clamp(0.0, spare);
    // Keep the same space for short fields of the same role. If all optional
    // fields are hidden, let the action area absorb the remaining room.
    final share = (spare - extra) / math.max(1, count - 1);
    return [
      for (final (i, field) in fields.indexed)
        if (i == 0)
          minimum(0) + (count == 1 && !actions ? spare : extra)
        else if (field.$2 == DeskField.actions && count > 1)
          minimum(i)
        else
          minimum(i) + share,
    ];
  }
}

/// A single type hierarchy for every row, including the interactive gallery.
class DeskGridCell extends StatelessWidget {
  const DeskGridCell({
    super.key,
    required this.field,
    required this.child,
    required this.detailed,
    this.identity = false,
  });
  final DeskField field;
  final Widget child;
  final bool identity, detailed;

  static TextStyle style(
    BuildContext context, {
    bool identity = false,
    bool numeric = false,
  }) => Theme.of(context).textTheme.bodyMedium!.copyWith(
    fontWeight: identity ? FontWeight.w600 : FontWeight.w400,
    fontFeatures: numeric ? const [FontFeature.tabularFigures()] : null,
  );

  @override
  Widget build(BuildContext context) {
    final numeric = field == DeskField.number;
    final value = child;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
      alignment: numeric
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: DefaultTextStyle(
        textAlign: numeric ? TextAlign.end : TextAlign.start,
        style: style(context, identity: identity, numeric: numeric),
        maxLines: detailed ? 3 : 2,
        overflow: TextOverflow.ellipsis,
        child: value is Text && value.data != null
            ? Tooltip(
                message: value.data!,
                excludeFromSemantics: true,
                child: value,
              )
            : value,
      ),
    );
  }
}

class DeskGridSummary extends StatelessWidget {
  const DeskGridSummary(this.text, {super.key, this.compact = false});
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      vertical: Desk.inset,
      horizontal: compact ? 0 : Desk.inset,
    ),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

/// The sort marker belongs next to the label even when a numeric column
/// grows. Reserve its space in every state so sorting never moves the text.
class _Heading extends StatefulWidget {
  const _Heading(this.column, this.direction, this.activate);
  final DeskColumn column;
  final DataGridSortDirection? direction;
  final VoidCallback? activate;

  @override
  State<_Heading> createState() => _HeadingState();
}

class _HeadingState extends State<_Heading> {
  bool hovered = false, focused = false;

  @override
  Widget build(BuildContext context) {
    final (title, field) = widget.column;
    final theme = Theme.of(context);
    final numeric = field == DeskField.number;
    final sortable = widget.activate != null;
    final active = widget.direction != null;
    final touch = switch (theme.platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final color = active
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final icon = Opacity(
      opacity: active || hovered || focused || touch ? 1 : 0,
      child: Icon(
        switch (widget.direction) {
          null => Icons.unfold_more,
          DataGridSortDirection.ascending => Icons.arrow_upward,
          DataGridSortDirection.descending => Icons.arrow_downward,
        },
        size: 16,
        color: color,
      ),
    );
    final fr = Localizations.localeOf(context).languageCode == 'fr';
    return Semantics(
      button: sortable,
      onTap: widget.activate,
      value: switch (widget.direction) {
        null => null,
        DataGridSortDirection.ascending => fr ? 'Tri croissant' : 'Ascending',
        DataGridSortDirection.descending =>
          fr ? 'Tri décroissant' : 'Descending',
      },
      child: FocusableActionDetector(
        enabled: sortable,
        onShowHoverHighlight: (v) => setState(() => hovered = v),
        onShowFocusHighlight: (v) => setState(() => focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.activate?.call();
              return null;
            },
          ),
        },
        child: Container(
          foregroundDecoration: focused
              ? BoxDecoration(
                  border: Border.all(
                    color: theme.colorScheme.primary,
                    width: 2,
                  ),
                )
              : null,
          padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
          child: Row(
            mainAxisAlignment: numeric
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            spacing: Desk.micro,
            children: [
              if (sortable && numeric) icon,
              Flexible(
                child: Tooltip(
                  message: title,
                  excludeFromSemantics: true,
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: numeric ? TextAlign.end : TextAlign.start,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 12,
                      color: color,
                    ),
                  ),
                ),
              ),
              if (sortable && !numeric) icon,
            ],
          ),
        ),
      ),
    );
  }
}

/// Default grid for a bounded page. The host owns authorized rows, stable
/// column keys, typed sorting, stored widths, pagination and compact records.
class DeskDataGrid extends StatelessWidget {
  const DeskDataGrid({
    super.key,
    required this.source,
    required this.columns,
    this.detailed = false,
    this.onResize,
    this.onSorted,
    this.frozenColumns = 1,
    this.sortable = true,
  });

  /// Directory entry point. Syncfusion handles pointer sorting and row
  /// selection. The same typed sort is also reachable from a focused heading.
  static Widget directory({
    required DeskGridLayout layout,
    required DataGridSource source,
    Map<int, double> resized = const {},
    ColumnResizeUpdateCallback? onResize,
  }) => StatefulBuilder(
    builder: (context, refresh) {
      final widths = layout.widths;
      final sorted = source.sortedColumns.firstOrNull;
      GridColumn column(int i, DeskColumn field) {
        final sortable = field.$2 != DeskField.actions;
        final direction = sorted?.name == '$i' ? sorted?.sortDirection : null;
        final maximum =
            i == 0 && layout.fields.length - layout.hidden.length > 1
            ? math.max(layout.width / 2, layout.minimum(i))
            : double.infinity;
        return GridColumn(
          columnName: '$i',
          visible: !layout.hidden.contains(i),
          allowSorting: sortable,
          minimumWidth: layout.minimum(i),
          maximumWidth: maximum.isFinite ? maximum : double.nan,
          width: (resized[i] ?? widths[i]).clamp(layout.minimum(i), maximum),
          label: _Heading(
            field,
            direction,
            sortable
                ? () {
                    refresh(() {
                      source.sortedColumns.clear();
                      if (direction != DataGridSortDirection.descending) {
                        source.sortedColumns.add(
                          SortColumnDetails(
                            name: '$i',
                            sortDirection: direction == null
                                ? DataGridSortDirection.ascending
                                : DataGridSortDirection.descending,
                          ),
                        );
                      }
                    });
                    source.sort();
                  }
                : null,
          ),
        );
      }

      return DeskDataGrid(
        source: source,
        detailed: layout.detailed,
        onResize: onResize,
        onSorted: (_, _) => refresh(() {}),
        columns: [
          for (final (i, field) in layout.fields.indexed) column(i, field),
        ],
      );
    },
  );

  final DataGridColumnSortChangedCallback? onSorted;
  final DataGridSource source;
  final List<GridColumn> columns;
  final bool detailed, sortable;
  final int frozenColumns;
  final ColumnResizeUpdateCallback? onResize;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final customHeaders = columns.firstOrNull?.label is _Heading;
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
        sortIcon: customHeaders ? const SizedBox.shrink() : null,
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
        columnSizer: customHeaders
            ? (ColumnSizer()..iconsOuterPadding = EdgeInsets.zero)
            : null,
        onColumnSortChanged: onSorted,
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
