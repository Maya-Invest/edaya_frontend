import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'lang.dart';
import 'theme.dart';

/// One day of a [DayChart]. A null outcome means it is unknown, not zero.
class DayPoint {
  const DayPoint(this.date, this.total, this.outcomes);
  final String date;
  final int total;
  final List<int?> outcomes;
}

class ChartSeries {
  const ChartSeries(this.label, this.color);
  final String label;
  final Color color;
}

/// Volume above, outcomes below, one time axis and one readout.
///
/// Outcomes are far smaller than volume and may overlap, so they get their own
/// scale instead of a second axis or a stack.
class DayChart extends StatefulWidget {
  const DayChart({
    super.key,
    required this.days,
    required this.total,
    required this.outcomes,
    required this.summary,
  });

  final List<DayPoint> days;
  final ChartSeries total;
  final List<ChartSeries> outcomes;

  /// What a screen reader hears instead of the drawing.
  final String summary;

  @override
  State<DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<DayChart> with LevitStateMixin {
  late final _active = own(LxVar<int?>(null));
  static const _left = 40.0;

  void _point(Offset at, double width) {
    final slot = (width - _left) / widget.days.length;
    _active.value = ((at.dx - _left) / slot).floor().clamp(0, widget.days.length - 1);
  }

  void _step(int delta) {
    final last = widget.days.length - 1;
    _active.value = ((_active.value ?? (delta > 0 ? -1 : last + 1)) + delta).clamp(0, last);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Semantics(
      label: widget.summary,
      child: Focus(
        onFocusChange: (on) => on ? null : _active.value = null,
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _step(1);
          } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _step(-1);
          } else {
            return KeyEventResult.ignored;
          }
          return KeyEventResult.handled;
        },
        // The height is fixed out here so a parent can measure the chart.
        child: SizedBox(
          height: 236,
          child: LayoutBuilder(
            builder: (context, box) => MouseRegion(
              onHover: (e) => _point(e.localPosition, box.maxWidth),
              onExit: (_) => _active.value = null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (e) => _point(e.localPosition, box.maxWidth),
                child: LWatch(() {
                  final active = _active();
                  final lang = context.lang;
                  final slot = (box.maxWidth - _left) / widget.days.length;
                  final center = active == null ? 0.0 : _left + slot * (active + .5);
                  const width = 196.0;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: ExcludeSemantics(
                          child: CustomPaint(
                            painter: _DayPainter(
                              days: widget.days,
                              total: widget.total.color,
                              outcomes: [for (final s in widget.outcomes) s.color],
                              active: active,
                              line: c.line,
                              hover: c.fill,
                              text: context.type.labelSmall!,
                              label: lang.day,
                              number: lang.number,
                              direction: Directionality.of(context),
                            ),
                          ),
                        ),
                      ),
                      if (active != null)
                        Positioned(
                          top: 0,
                          left: center + 14 + width > box.maxWidth
                              ? max(0, center - width - 14)
                              : center + 14,
                          width: width,
                          child: IgnorePointer(
                            child: Semantics(
                              liveRegion: true,
                              child: _Readout(widget.days[active], widget.total, widget.outcomes),
                            ),
                          ),
                        ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout(this.day, this.total, this.outcomes);
  final DayPoint day;
  final ChartSeries total;
  final List<ChartSeries> outcomes;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    Widget row(ChartSeries series, int? value) => Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          SeriesKey(series.color),
          const SizedBox(width: Gap.sm),
          Expanded(child: Text(series.label, style: context.type.labelSmall)),
          Text(
            value == null ? '—' : context.lang.number(value),
            style: context.type.labelMedium!.copyWith(fontFeatures: tabular),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Corner.control),
        border: Border.all(color: c.line),
        boxShadow: const [
          BoxShadow(color: Color(0x240F172A), blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.lang.longDay(day.date), style: context.type.labelMedium),
          row(total, day.total),
          for (final (i, series) in outcomes.indexed) row(series, day.outcomes[i]),
        ],
      ),
    );
  }
}

/// The colored square that ties a label to its marks.
class SeriesKey extends StatelessWidget {
  const SeriesKey(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
  );
}

class _DayPainter extends CustomPainter {
  _DayPainter({
    required this.days,
    required this.total,
    required this.outcomes,
    required this.active,
    required this.line,
    required this.hover,
    required this.text,
    required this.label,
    required this.number,
    required this.direction,
  });

  final List<DayPoint> days;
  final Color total, line, hover;
  final List<Color> outcomes;
  final int? active;
  final TextStyle text;
  final String Function(String) label;
  final String Function(num) number;
  final TextDirection direction;

  static const _left = _DayChartState._left;

  /// The next round number, so the axis reads without arithmetic.
  static int _ceil(int value) {
    if (value <= 4) return 4;
    final unit = pow(10, (log(value) / ln10).floor()).toInt();
    for (final step in const [1, 2, 4, 5, 8, 10]) {
      if (value <= step * unit) return step * unit;
    }
    return 10 * unit;
  }

  void _write(Canvas canvas, String value, Offset at, {bool end = false, bool middle = false}) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: text),
      textDirection: direction,
    )..layout();
    canvas.drawText(
      painter,
      at -
          Offset(
            end
                ? painter.width
                : middle
                ? painter.width / 2
                : 0,
            0,
          ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const upper = 128.0, gap = 22.0, lower = 58.0;
    final slot = (size.width - _left) / days.length;
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    if (active != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_left + slot * active!, 0, slot, upper + gap + lower),
          const Radius.circular(4),
        ),
        Paint()..color = hover,
      );
    }

    void panel(double top, double height, int peak) {
      for (final part in const [0.0, .5, 1.0]) {
        final y = top + height * part;
        canvas.drawLine(Offset(_left, y), Offset(size.width, y), grid);
        if (part == .5) continue;
        _write(canvas, number(part == 0 ? peak : 0), Offset(_left - 8, y - 7), end: true);
      }
    }

    void bar(double x, double width, double bottom, double height, Color color) {
      if (height <= 0) return;
      final h = max(2.0, height);
      final r = Radius.circular(min(4, min(width / 2, h)));
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(x, bottom - h, width, h), topLeft: r, topRight: r),
        Paint()..color = color,
      );
    }

    final peak = _ceil(days.map((d) => d.total).fold(0, max));
    final low = _ceil(days.expand((d) => d.outcomes).map((v) => v ?? 0).fold(0, max));
    const top = 8.0;
    panel(top, upper - top, peak);
    const second = upper + gap;
    panel(second, lower, low);

    for (final (i, day) in days.indexed) {
      final x = _left + slot * i;
      final wide = min(24.0, slot - 2);
      bar(x + (slot - wide) / 2, wide, upper, (upper - top) * day.total / peak, total);
      final count = outcomes.length;
      final each = min(10.0, (slot - 2 - 2 * (count - 1)) / count);
      final group = each * count + 2 * (count - 1);
      for (var s = 0; s < count; s++) {
        final value = day.outcomes[s];
        if (value == null) continue;
        bar(
          x + (slot - group) / 2 + s * (each + 2),
          each,
          second + lower,
          lower * value / low,
          outcomes[s],
        );
      }
    }

    // As many dates as fit without touching, always the first.
    final every = max(1, (64 / slot).ceil());
    for (var i = 0; i < days.length; i += every) {
      _write(
        canvas,
        label(days[i].date),
        Offset(_left + slot * (i + .5), second + lower + 8),
        middle: true,
      );
    }
  }

  @override
  bool shouldRepaint(_DayPainter old) =>
      old.active != active ||
      old.days != days ||
      old.total != total ||
      old.line != line ||
      old.text != text ||
      old.label != label;
}

extension on Canvas {
  void drawText(TextPainter painter, Offset at) => painter.paint(this, at);
}
