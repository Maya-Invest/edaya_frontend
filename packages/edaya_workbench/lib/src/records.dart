import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lang.dart';
import 'theme.dart';

/// A column that leaves the row when the list is narrower than [from].
class Col<T> {
  const Col({
    required this.label,
    required this.cell,
    this.width,
    this.flex = 1,
    this.from = 0,
    this.end = false,
    this.sort,
    this.narrow,
  });

  final String label;
  final Widget Function(BuildContext context, T item) cell;
  final double? width;
  final int flex;
  final double from;
  final bool end;

  /// The server's name for this order. The heading then sorts the list.
  final String? sort;

  /// What the cell shows instead while the list is narrower than [below], to
  /// keep what a hidden column said.
  final ({double below, Widget Function(BuildContext context, T item) cell})? narrow;

  Widget show(BuildContext context, T item, double width) => switch (narrow) {
    (:final below, :final cell) when width < below => cell(context, item),
    _ => cell(context, item),
  };
}

/// Dense, keyboard-driven rows. Every row opens; row actions live in the panel
/// it opens, so lists stay scannable.
class RecordList<T> extends StatefulWidget {
  const RecordList({
    super.key,
    required this.items,
    required this.columns,
    required this.idOf,
    required this.labelOf,
    required this.onOpen,
    this.selectedId,
    this.dimmed = false,
    this.leading,
    this.groupOf,
    this.groupColor,
    this.checked,
    this.onCheck,
    this.sort,
    this.descending = false,
    this.onSort,
  });

  final List<T> items;
  final List<Col<T>> columns;
  final String Function(T item) idOf;
  final String Function(T item) labelOf;
  final ValueChanged<T> onOpen;
  final String? selectedId;
  final bool dimmed;
  final Widget Function(BuildContext context, T item)? leading;

  /// Consecutive rows with the same group share one heading.
  final String Function(T item)? groupOf;

  /// The color of those headings, when they stand out from the rows.
  final Color? groupColor;

  /// Chosen rows, when an action can apply to several at once.
  final Set<String>? checked;
  final ValueChanged<Set<String>>? onCheck;

  final String? sort;
  final bool descending;
  final void Function(String sort, bool descending)? onSort;

  @override
  State<RecordList<T>> createState() => _RecordListState<T>();
}

class _RecordListState<T> extends State<RecordList<T>> {
  final _nodes = <String, FocusNode>{};

  FocusNode _node(String id) => _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'row $id'));

  final _scroll = ScrollController();
  double? _kept, _shifted;

  // A record opens beside the list and gives it more height, which moves the
  // end of the list. Closing the record brings back the rows that were there,
  // unless the person scrolled meanwhile.
  void _keepPlace(bool opens) {
    final now = _scroll.hasClients ? _scroll.offset : null;
    if (opens) _kept = now;
    final back = !opens && now != null && now == _shifted ? _kept : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (opens) _shifted = _scroll.offset;
      if (back != null) _scroll.jumpTo(back.clamp(0, _scroll.position.maxScrollExtent));
    });
  }

  @override
  void didUpdateWidget(RecordList<T> old) {
    super.didUpdateWidget(old);
    final opens = widget.selectedId != null;
    if (opens != (old.selectedId != null)) _keepPlace(opens);
    final live = widget.items.map(widget.idOf).toSet();
    _nodes.removeWhere((id, node) {
      if (live.contains(id)) return false;
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
      return true;
    });
  }

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _move(int delta) {
    if (widget.items.isEmpty) return;
    var index = widget.items.indexWhere((i) => _nodes[widget.idOf(i)]?.hasFocus ?? false);
    if (index < 0) index = widget.items.indexWhere((i) => widget.idOf(i) == widget.selectedId);
    final next = (index + delta).clamp(0, widget.items.length - 1);
    if (next == index) return;
    final item = widget.items[next];
    _node(widget.idOf(item)).requestFocus();
    // With a panel open, the arrows walk through records.
    if (widget.selectedId != null) widget.onOpen(item);
  }

  Widget _heading(BuildContext context, Col<T> col) {
    final active = col.sort != null && widget.sort == col.sort;
    final text = Text(
      col.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.labelSmall!.copyWith(
        color: active ? context.ed.ink : null,
        fontWeight: active ? FontWeight.w600 : null,
      ),
    );
    if (col.sort == null || widget.onSort == null) return ExcludeSemantics(child: text);
    return Semantics(
      button: true,
      label: context.t('Sort by ${col.label}', 'Trier par ${col.label}'),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => widget.onSort!(col.sort!, active && !widget.descending),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: text),
            Icon(
              active && widget.descending ? Icons.arrow_drop_down : Icons.arrow_drop_up,
              size: 18,
              color: active ? context.ed.primary : context.ed.line,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = context.ed;
      final cols = [
        for (final (i, col) in widget.columns.indexed)
          if (i == 0 || box.maxWidth >= col.from) col,
      ];
      final checks = widget.checked != null && box.maxWidth >= 420;
      final every = checks && widget.items.every((i) => widget.checked!.contains(widget.idOf(i)));
      final showHead = box.maxWidth >= 520;
      // On a phone one column takes the room and the others stay their size.
      final main = max(0, cols.indexWhere((col) => col.width == null));
      Widget lay(List<Widget> cells) => Row(
        children: [
          for (final (i, cell) in cells.indexed) ...[
            if (i > 0) const SizedBox(width: Gap.lg),
            if (cols[i].width case final width?)
              SizedBox(
                width: width,
                child: Align(
                  alignment: cols[i].end
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: cell,
                ),
              )
            else if (!showHead && i != main)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .4),
                child: cell,
              )
            else
              Expanded(
                flex: cols[i].flex,
                child: Align(
                  alignment: cols[i].end
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: cell,
                ),
              ),
          ],
        ],
      );
      String? group;
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        },
        child: Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Corner.surface),
            border: Border.all(color: c.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showHead)
                  Container(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      checks ? 6 : (widget.leading == null ? Gap.lg : 64),
                      checks ? 2 : 10,
                      Gap.lg,
                      checks ? 2 : 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.line)),
                    ),
                    child: Row(
                      children: [
                        if (checks) ...[
                          Checkbox(
                            tristate: true,
                            semanticLabel: context.t(
                              'Select every row shown',
                              'Sélectionner toutes les lignes affichées',
                            ),
                            value: every ? true : (widget.checked!.isEmpty ? false : null),
                            onChanged: (_) => widget.onCheck?.call(
                              every ? {} : widget.items.map(widget.idOf).toSet(),
                            ),
                          ),
                          SizedBox(width: widget.leading == null ? Gap.xs : 50),
                        ],
                        Expanded(child: lay([for (final col in cols) _heading(context, col)])),
                      ],
                    ),
                  ),
                Flexible(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: widget.dimmed ? .5 : 1,
                    child: ListView.builder(
                      controller: _scroll,
                      shrinkWrap: true,
                      itemCount: widget.items.length,
                      itemBuilder: (context, i) {
                        final item = widget.items[i];
                        final id = widget.idOf(item);
                        final selected = id == widget.selectedId;
                        group = i == 0 ? null : widget.groupOf?.call(widget.items[i - 1]);
                        final heading = widget.groupOf?.call(item);
                        final chosen = checks && widget.checked!.contains(id);
                        final line = Semantics(
                          button: true,
                          selected: selected,
                          label: widget.labelOf(item),
                          child: InkWell(
                            focusNode: _node(id),
                            onTap: () => widget.onOpen(item),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 56),
                              padding: EdgeInsetsDirectional.fromSTEB(
                                checks ? 1 : Gap.lg - 3,
                                8,
                                Gap.lg,
                                8,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? c.tint.withValues(alpha: .6) : null,
                                border: BorderDirectional(
                                  start: BorderSide(
                                    width: 3,
                                    color: selected ? c.primary : Colors.transparent,
                                  ),
                                  top: i == 0 || heading != group
                                      ? BorderSide.none
                                      : BorderSide(color: c.line),
                                ),
                              ),
                              child: ExcludeSemantics(
                                child: Row(
                                  children: [
                                    if (widget.leading != null) ...[
                                      widget.leading!(context, item),
                                      const SizedBox(width: Gap.md),
                                    ],
                                    Expanded(
                                      child: lay([for (final col in cols) col.show(context, item, box.maxWidth)]),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                        final row = !checks
                            ? line
                            : ColoredBox(
                                color: chosen ? c.wash : Colors.transparent,
                                child: Row(
                                  children: [
                                    const SizedBox(width: 6),
                                    Checkbox(
                                      value: chosen,
                                      semanticLabel: context.t(
                                        'Select ${widget.labelOf(item)}',
                                        'Sélectionner ${widget.labelOf(item)}',
                                      ),
                                      onChanged: (_) => widget.onCheck?.call(
                                        chosen
                                            ? ({...widget.checked!}..remove(id))
                                            : {...widget.checked!, id},
                                      ),
                                    ),
                                    Expanded(child: line),
                                  ],
                                ),
                              );
                        if (heading == null || heading == group) return row;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              color: c.wash,
                              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 7),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  heading,
                                  style: context.type.labelSmall!.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: widget.groupColor,
                                  ),
                                ),
                              ),
                            ),
                            row,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A row's main text with one quieter line under it.
class TwoLine extends StatelessWidget {
  const TwoLine(this.title, [this.detail]) : super(key: null);

  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.titleSmall),
      if (detail != null && detail!.isNotEmpty)
        Text(detail!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.bodySmall),
    ],
  );
}

/// Single-line secondary cell text.
class Cell extends StatelessWidget {
  const Cell(this.text) : super(key: null);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: context.type.bodyMedium!.copyWith(fontFeatures: tabular),
  );
}
