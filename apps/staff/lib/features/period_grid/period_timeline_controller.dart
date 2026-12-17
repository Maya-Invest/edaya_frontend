import 'dart:async';
import 'dart:math' as math;

import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'period_definition.dart';
import 'period_grid_controller.dart';

class WeekGeometry {
  WeekGeometry(this.width, this.days, Definitions slots, this.scale)
    : first =
          slots.fold<int>(7, (h, s) => math.min(h, s.time.start ~/ 60)) * 60,
      last =
          slots.fold<int>(17, (h, s) => math.max(h, (s.time.end / 60).ceil())) *
          60,
      items = placeSlots(
        slots.where((s) => days.contains(s.time.day)).toList(),
      );
  final double width, scale;
  final List<Weekday> days;
  final List<PlacedSlot> items;
  final int first, last;
  double get ppm => Desk.calendarCell / 30 * scale;
  double get column => width / days.length;
  double get height => (last - first) * ppm;
  double top(int time) => (time - first) * ppm;
  Weekday dayAt(Offset point) =>
      days[(point.dx / column).floor().clamp(0, days.length - 1)];
  int timeAt(Offset point) => snap(first + point.dy / ppm);
  Rect rect(TimeRange time, {int lane = 0, int count = 1}) => Rect.fromLTWH(
    column * (days.indexOf(time.day) + lane / count),
    top(time.start),
    column / count,
    (time.end - time.start) * ppm,
  );
}

typedef _Drag = ({
  Offset origin,
  PeriodSlot? slot,
  WeekGeometry layout,
  bool resize,
});

class PeriodTimelineController extends LevitController {
  PeriodTimelineController(this.grid);
  final PeriodGridController grid;
  final _preview = LxVar<TimeRange?>(null, isSensitive: true);
  final _focus = LxVar<String?>(null, isSensitive: true);
  _Drag? _drag;
  late final scroll = own(ScrollController());
  TimeRange? get preview => _preview.value;
  bool get active => grid.editable && !grid.saving && grid.target == null;
  bool focused(PeriodSlot slot) => _focus.value == slot.id;
  void focus(PeriodSlot slot, bool value) {
    if (value) {
      _focus.value = slot.id;
    } else if (focused(slot)) {
      _focus.value = null;
    }
  }

  void edit(PeriodSlot slot) => grid.open(GridAction.slot, id: slot.id);
  void remove(PeriodSlot slot) => grid.open(GridAction.remove, id: slot.id);
  void adjust(PeriodSlot slot, int minutes, {bool shift = false}) {
    if (!active) return;
    final time = slot.time;
    unawaited(
      grid.move(slot, (
        day: time.day,
        start: time.start + (shift ? minutes : 0),
        end: time.end + minutes,
      )),
    );
  }

  void start(WeekGeometry g, Offset point) {
    if (!active) return;
    PeriodSlot? hit;
    var resize = false;
    for (final entry in g.items) {
      final box = g.rect(entry.slot.time, lane: entry.lane, count: entry.count);
      if (!box.contains(point)) continue;
      hit = entry.slot;
      resize = box.bottom - point.dy <= math.min(12, box.height / 2);
      break;
    }
    _drag = (origin: point, slot: hit, resize: resize, layout: g);
  }

  void update(Offset point) {
    final drag = _drag;
    if (!active || drag == null) return;
    final g = drag.layout;
    final time = drag.slot?.time;
    if (time == null) {
      final a = g.timeAt(drag.origin), b = g.timeAt(point);
      _preview.value = (
        day: g.dayAt(drag.origin),
        start: math.min(a, b),
        end: math.max(a, b),
      );
    } else {
      final delta = (point.dy - drag.origin.dy) / g.ppm;
      final start = snap(time.start + delta);
      _preview.value = drag.resize
          ? (day: time.day, start: time.start, end: snap(time.end + delta))
          : (
              day: g.dayAt(point),
              start: start,
              end: start + time.end - time.start,
            );
    }
  }

  void cancel() {
    _preview.value = null;
    _drag = null;
  }

  void finish() {
    final range = preview;
    final slot = _drag?.slot;
    cancel();
    if (range == null || !active) return;
    if (slot == null) {
      grid.draw(range);
    } else {
      unawaited(grid.move(slot, range));
    }
  }
}
