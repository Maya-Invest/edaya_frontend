import '../../design/edaya.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

import '../../session.dart';

/// Only the current, authorized page is passed to the grid. Server paging and
/// filter state remain owned by the route, including notification nextOffset.
class AdminGrid extends StatefulWidget {
  const AdminGrid({
    super.key,
    required this.tools,
    this.numeric = const {},
    this.expandedTools,
    required this.columns,
    required this.records,
    required this.cells,
    required this.sortValues,
    required this.paged,
    required this.session,
  });
  final Widget? tools, expandedTools;
  final Set<int> numeric;
  final List<String> columns;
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
    final last = columns.length - 1;
    final theme = Theme.of(context);
    source.bodyStyle = theme.textTheme.bodyMedium!;
    final c = theme.colorScheme;
    final header = theme.textTheme.labelLarge?.copyWith(
      fontSize: 12,
      color: theme.colorScheme.onSurfaceVariant,
    );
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
                  child: Text(columns[i]),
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
          builder: (context, box) {
            final count = columns.length - hidden.length;
            final scale = math.max(
              1.0,
              MediaQuery.textScalerOf(context).scale(14) / 14,
            );
            final actionWidth = Desk.actions * scale;
            // Let the identity take spare width before spreading short values.
            final available = box.maxWidth - actionWidth;
            final identity = math.min(
              box.maxWidth * .5,
              available * (count == 2 ? 1 : .42),
            );

            final firstWidth = math.min(
              identity,
              available - (count - 2) * 112,
            );
            return DeskDataGrid(
              source: source,
              detailed: source.multiline,
              onResize: (details) {
                setState(
                  () => widths[int.parse(details.column.columnName)] =
                      details.width,
                );
                return true;
              },
              columns: [
                for (final (i, title) in columns.indexed)
                  GridColumn(
                    columnName: '$i',
                    visible: !hidden.contains(i),
                    allowSorting: i != last,
                    sortIconPosition: widget.numeric.contains(i)
                        ? ColumnHeaderIconPosition.start
                        : ColumnHeaderIconPosition.end,
                    minimumWidth: i == last ? actionWidth : 112,
                    maximumWidth: i == 0 ? box.maxWidth * .5 : double.nan,
                    width: i == 0
                        ? math.min(widths[i] ?? firstWidth, box.maxWidth * .5)
                        : widths[i] ??
                              (i == last
                                  ? (count == 2
                                        ? box.maxWidth - firstWidth
                                        : actionWidth)
                                  : math.max(
                                      112.0,
                                      (available - firstWidth) / (count - 2),
                                    )),
                    label: Align(
                      widthFactor: widget.numeric.contains(i) ? null : 1,
                      // Let the sort arrow follow a text label instead of
                      // crowding the next column’s leading numeric arrow.
                      alignment: widget.numeric.contains(i)
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Desk.inset,
                        ),
                        child: Tooltip(
                          message: title,
                          excludeFromSemantics: true,
                          child: Text(
                            title,
                            style: header,
                            textAlign: widget.numeric.contains(i)
                                ? TextAlign.end
                                : TextAlign.start,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 12,
            horizontal: Desk.inset,
          ),
          child: Text(
            resultSummary(widget.session, widget.records.length, widget.paged),
            style: theme.textTheme.bodySmall,
          ),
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
    'Sorting applies to this page only',
    'Le tri s’applique à cette page uniquement',
  );
}

// Each data row keeps its own controls when the grid reorders it. Never use
// the visible row index to decide which record an action should mutate.
class _PageSource extends DataGridSource {
  final Set<int> numeric;
  _PageSource(AdminGrid grid) : numeric = grid.numeric {
    for (final record in grid.records) {
      final values = grid.sortValues(record);
      final cells = grid.cells(record);
      assert(values.length + 1 == grid.columns.length);
      assert(cells.length == grid.columns.length);
      multiline |= cells
          .take(cells.length - 1)
          .any(
            (cell) =>
                cell is Column ||
                cell is Wrap ||
                (cell is Text && (cell.data?.contains('\n') ?? false)),
          );
      final row = DataGridRow(
        cells: [
          for (final (i, value) in values.indexed)
            DataGridCell(columnName: '$i', value: value),
          DataGridCell(columnName: '${values.length}', value: null),
        ],
      );
      rows.add(row);
      _content[row] = cells;
    }
  }
  bool multiline = false;
  final _content = <DataGridRow, List<Widget>>{};
  @override
  final rows = <DataGridRow>[];
  late TextStyle bodyStyle;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) => DataGridRowAdapter(
    key: ObjectKey(row),
    cells: [
      for (final (index, cell) in _content[row]!.indexed)
        Container(
          alignment: numeric.contains(index)
              ? Alignment.centerRight
              : Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
          child: DefaultTextStyle.merge(
            textAlign: numeric.contains(index)
                ? TextAlign.end
                : TextAlign.start,
            style: numeric.contains(index)
                ? bodyStyle.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )
                : index == 0
                ? bodyStyle.copyWith(fontWeight: FontWeight.w500)
                : bodyStyle,
            child: cell is Text && cell.data != null
                ? Tooltip(
                    message: cell.data!,
                    excludeFromSemantics: true,
                    child: DefaultTextStyle.merge(
                      maxLines: multiline ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      child: cell,
                    ),
                  )
                : cell,
          ),
        ),
    ],
  );
}
