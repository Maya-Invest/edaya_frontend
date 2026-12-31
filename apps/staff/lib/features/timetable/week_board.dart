import 'dart:math';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../core/week.dart';

/// Something on a week: a lesson, an assessment, a homework deadline.
class BoardItem {
  const BoardItem({
    required this.id,
    required this.day,
    required this.start,
    this.end,
    required this.title,
    this.lines = const [],
    this.tone = Tone.primary,
    this.faded = false,
    this.movable = false,
  });
  final String id, title;
  final DateTime day;

  /// Minutes since midnight. Without an [end] it is a single moment.
  final int start;
  final int? end;
  final List<String> lines;
  final Tone tone;
  final bool faded, movable;

  String get times => end == null ? clockText(start) : '${clockText(start)} – ${clockText(end!)}';
}

/// A note about a whole day, such as a holiday.
class DayMark {
  const DayMark(this.label, {this.closed = false});
  final String label;
  final bool closed;
}

(Color, Color) _colors(BuildContext context, Tone tone) {
  final c = context.ed;
  return switch (tone) {
    Tone.primary => (c.tint, c.primary),
    Tone.info => (c.infoSoft, c.info),
    Tone.ok => (c.okSoft, c.ok),
    Tone.warn => (c.warnSoft, c.warn),
    Tone.danger => (c.dangerSoft, c.danger),
    Tone.neutral => (c.fill, c.muted),
  };
}

/// A week as columns of hours, or as a list of days when there is no room.
///
/// A movable item can be dragged to another day and hour. Everything else is
/// reachable with the keyboard, and each item offers the same move as a form.
class WeekBoard extends StatelessWidget {
  const WeekBoard({
    super.key,
    required this.monday,
    required this.items,
    required this.onOpen,
    this.today,
    this.marks = const {},
    this.onMove,
    this.canDrop,
    this.onAdd,
    this.selectedId,
    this.dated = true,
  });

  /// Off when the week stands for every week.
  final bool dated;
  final DateTime monday;
  final DateTime? today;
  final List<BoardItem> items;
  final Map<DateTime, List<DayMark>> marks;
  final void Function(BoardItem item) onOpen;
  final void Function(BoardItem item, DateTime day, int minute)? onMove;
  final bool Function(BoardItem item, DateTime day)? canDrop;

  /// Starts something new at the hour that was clicked.
  final void Function(DateTime day, int minute)? onAdd;
  final String? selectedId;

  static const _scale = 1.15;
  static const _gutter = 52.0;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (var i = 0; i < 7; i++)
        if (i < 6 || items.any((item) => item.day.weekday == 7)) addDays(monday, i),
    ];
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 680 ? _agenda(context, days) : _grid(context, days),
    );
  }

  List<BoardItem> _on(DateTime day) =>
      items.where((item) => item.day == day).toList()..sort((a, b) => a.start.compareTo(b.start));

  Widget _heading(BuildContext context, DateTime day, {bool center = true}) {
    final c = context.ed;
    final now = day == today;
    return Column(
      crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          weekdayName(weekdayKeys[day.weekday - 1], context.t),
          style: context.type.labelSmall!.copyWith(color: now ? c.primary : null),
        ),
        if (dated)
          Text(
            context.lang.day(dayKey(day)),
            style: context.type.titleSmall!.copyWith(color: now ? c.primary : null),
          ),
        for (final mark in marks[day] ?? const <DayMark>[])
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              mark.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.labelSmall!.copyWith(color: mark.closed ? c.warn : c.muted),
            ),
          ),
      ],
    );
  }

  Widget _agenda(BuildContext context, List<DateTime> days) => ListView(
    children: [
      for (final day in days) ...[
        Padding(
          padding: const EdgeInsets.only(top: Gap.md, bottom: Gap.xs),
          child: Semantics(header: true, child: _heading(context, day, center: false)),
        ),
        if (_on(day).isEmpty)
          Text(context.t('Nothing planned', 'Rien de prévu'), style: context.type.bodySmall),
        for (final item in _on(day))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.xs),
            child: _Tile(
              item,
              selected: item.id == selectedId,
              onTap: () => onOpen(item),
              room: 200,
            ),
          ),
      ],
    ],
  );

  Widget _grid(BuildContext context, List<DateTime> days) {
    final c = context.ed;
    final timed = items.where((i) => i.end != null);
    final from = (timed.map((i) => i.start).fold(7 * 60, min) ~/ 60) * 60;
    final until = ((timed.map((i) => i.end!).fold(17 * 60, max) + 59) ~/ 60) * 60;
    final height = (until - from) * _scale;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(Corner.surface),
        color: c.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: Gap.sm),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(width: _gutter),
                for (final day in days)
                  Expanded(child: Semantics(header: true, child: _heading(context, day))),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: SizedBox(
                height: height + Gap.sm,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: _gutter,
                      child: ExcludeSemantics(
                        child: Stack(
                          children: [
                            for (var hour = from; hour < until; hour += 60)
                              Positioned(
                                top: (hour - from) * _scale + 2,
                                right: 8,
                                child: Text(clockText(hour), style: context.type.labelSmall),
                              ),
                          ],
                        ),
                      ),
                    ),
                    for (final day in days)
                      Expanded(
                        child: _Column(
                          day: day,
                          from: from,
                          until: until,
                          scale: _scale,
                          items: _on(day),
                          closed: (marks[day] ?? const []).any((m) => m.closed),
                          today: day == today,
                          board: this,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Side by side when they overlap. The same item keeps its lane.
List<(BoardItem, int lane, int lanes)> lanesOf(List<BoardItem> items) {
  final out = <(BoardItem, int, int)>[];
  var group = <(BoardItem, int)>[];
  var ends = <int>[];
  var reach = -1;
  void flush() {
    for (final (item, lane) in group) {
      out.add((item, lane, ends.length));
    }
    group = [];
    ends = [];
    reach = -1;
  }

  for (final item in items) {
    final end = max(item.end ?? item.start + 20, item.start + 5);
    if (item.start >= reach) flush();
    var lane = ends.indexWhere((e) => e <= item.start);
    if (lane < 0) {
      lane = ends.length;
      ends.add(end);
    } else {
      ends[lane] = end;
    }
    group.add((item, lane));
    reach = max(reach, end);
  }
  flush();
  return out;
}

class _Column extends StatelessWidget {
  const _Column({
    required this.day,
    required this.from,
    required this.until,
    required this.scale,
    required this.items,
    required this.closed,
    required this.today,
    required this.board,
  });
  final DateTime day;
  final int from, until;
  final double scale;
  final List<BoardItem> items;
  final bool closed, today;
  final WeekBoard board;

  int _minute(double y) => ((from + y / scale) / 5).round() * 5;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return DragTarget<BoardItem>(
      onWillAcceptWithDetails: (drag) =>
          board.onMove != null && (board.canDrop?.call(drag.data, day) ?? true),
      onAcceptWithDetails: (drag) {
        final render = context.findRenderObject() as RenderBox?;
        if (render == null) return;
        final y = render.globalToLocal(drag.offset).dy;
        board.onMove!(drag.data, day, _minute(y).clamp(0, 1435));
      },
      builder: (context, hovering, _) => LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: board.onAdd == null || closed
              ? null
              : (tap) => board.onAdd!(day, (_minute(tap.localPosition.dy) ~/ 15) * 15),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: hovering.isNotEmpty
                  ? c.tint
                  : closed
                  ? c.fill
                  : today
                  ? c.wash
                  : null,
              border: Border(left: BorderSide(color: c.line)),
            ),
            child: Stack(
              children: [
                for (var hour = from; hour < until; hour += 60)
                  Positioned(
                    top: (hour - from) * scale,
                    left: 0,
                    right: 0,
                    child: Divider(height: 1, thickness: 1, color: c.line),
                  ),
                for (final (item, lane, lanes) in lanesOf(items))
                  Positioned(
                    top: (item.start - from).clamp(0, until - from) * scale + 1,
                    left: 3 + (box.maxWidth - 6) / lanes * lane,
                    width: (box.maxWidth - 6) / lanes - 2,
                    height: max(14, ((item.end ?? item.start + 20) - item.start) * scale - 2),
                    child: _drag(
                      context,
                      item,
                      _Tile(
                        item,
                        selected: item.id == board.selectedId,
                        onTap: () => board.onOpen(item),
                        room: ((item.end ?? item.start + 20) - item.start) * scale,
                      ),
                      (box.maxWidth - 6) / lanes - 2,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _drag(BuildContext context, BoardItem item, Widget child, double width) =>
      board.onMove == null || !item.movable
      ? child
      : Draggable<BoardItem>(
          data: item,
          feedback: Opacity(
            opacity: .85,
            child: SizedBox(
              width: width,
              height: ((item.end ?? item.start + 20) - item.start) * scale,
              child: Material(color: Colors.transparent, child: _Tile(item, room: 60)),
            ),
          ),
          childWhenDragging: Opacity(opacity: .3, child: child),
          child: child,
        );
}

class _Tile extends StatelessWidget {
  const _Tile(this.item, {this.onTap, this.selected = false, required this.room});
  final BoardItem item;
  final VoidCallback? onTap;
  final bool selected;

  /// Height there is, which decides how much is written.
  final double room;

  @override
  Widget build(BuildContext context) {
    final (soft, strong) = _colors(context, item.tone);
    final ink = context.ed.ink;
    final style = context.type.labelSmall!.copyWith(color: ink);
    return Semantics(
      button: true,
      selected: selected,
      label: [
        item.title,
        weekdayName(weekdayKeys[item.day.weekday - 1], context.t),
        item.times,
        ...item.lines,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: soft,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: selected ? BorderSide(color: strong, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.fromLTRB(8, room < 28 ? 0 : 4, 6, room < 28 ? 0 : 4),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: strong, width: 3)),
            ),
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: room >= 200 ? null : double.infinity,
                fit: OverflowBoxFit.deferToChild,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: room < 44 ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: (room < 28 ? context.type.labelSmall : context.type.labelMedium)!
                          .copyWith(
                            color: ink,
                            height: room < 28 ? 1.15 : null,
                            decoration: item.faded ? TextDecoration.lineThrough : null,
                          ),
                    ),
                    if (room >= 38) Text(item.times, maxLines: 1, style: style),
                    if (room >= 56)
                      for (final line in item.lines)
                        Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Moves from week to week, or straight to a date.
class WeekBar extends StatelessWidget {
  const WeekBar({
    super.key,
    required this.monday,
    required this.onChanged,
    this.today,
    this.first,
    this.last,
  });
  final DateTime monday;
  final DateTime? today, first, last;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final from = first == null ? null : mondayOf(first!);
    final to = last == null ? null : mondayOf(last!);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton(
          tooltip: t('Previous week', 'Semaine précédente'),
          onPressed: from != null && !monday.isAfter(from)
              ? null
              : () => onChanged(addDays(monday, -7)),
          icon: const Icon(Icons.chevron_left),
        ),
        TextButton(
          onPressed: () async {
            final chosen = await showDatePicker(
              context: context,
              initialDate: monday,
              firstDate: from ?? addDays(monday, -730),
              lastDate: last == null || last!.isBefore(monday) ? addDays(monday, 730) : last!,
              helpText: t('Go to a week', 'Aller à une semaine'),
            );
            if (chosen != null) {
              onChanged(mondayOf(DateTime.utc(chosen.year, chosen.month, chosen.day)));
            }
          },
          child: Text(
            '${lang.day(dayKey(monday))} – ${lang.date(dayKey(addDays(monday, 6)), utc: true)}',
          ),
        ),
        IconButton(
          tooltip: t('Next week', 'Semaine suivante'),
          onPressed: to != null && !monday.isBefore(to)
              ? null
              : () => onChanged(addDays(monday, 7)),
          icon: const Icon(Icons.chevron_right),
        ),
        if (today != null &&
            mondayOf(today!) != monday &&
            (from == null || !today!.isBefore(from)) &&
            (last == null || !today!.isAfter(last!)))
          OutlinedButton(
            onPressed: () => onChanged(mondayOf(today!)),
            child: Text(t('This week', 'Cette semaine')),
          ),
      ],
    );
  }
}
