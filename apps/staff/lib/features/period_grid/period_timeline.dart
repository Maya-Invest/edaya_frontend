import 'dart:ui' show PointerDeviceKind;
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'period_copy.dart';
import 'period_definition.dart';
import 'period_grid_controller.dart';
import 'period_timeline_controller.dart';

class PeriodTimeline extends LScopedView<PeriodTimelineController> {
  const PeriodTimeline(this.year, {super.key});
  final String year;
  @override
  List<Object?> get args => [year];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => PeriodTimelineController(scope.find<PeriodGridController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, PeriodTimelineController controller) {
    final c = controller;
    final grid = c.grid;
    final days = grid.days, selected = grid.day;
    final slots = grid.visible;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final axis = Desk.timeAxis * scale;
    final enabled = c.active;
    final preview = c.preview;
    final edit = grid.editable;
    final saving = grid.saving;
    return LayoutBuilder(
      builder: (ctx, box) {
        final narrow =
            (box.maxWidth - axis) / days.length < Desk.column * scale * .76;
        final g = WeekGeometry(
          (box.maxWidth - axis).clamp(1, double.infinity),
          narrow ? [selected] : days,
          slots,
          scale,
        );
        final labels = Row(
          children: [
            SizedBox(width: axis),
            for (final day in g.days)
              Expanded(
                child: Center(
                  child: Text(
                    weekday(context, day),
                    style: context.type.titleSmall,
                  ),
                ),
              ),
          ],
        );
        final canvas = Stack(
          children: [
            for (var i = 0; i < g.days.length; i++)
              Positioned(
                left: i * g.column,
                top: 0,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: context.colors.outlineVariant),
              ),
            for (var m = g.first; m < g.last; m += 30)
              Positioned(
                top: g.top(m),
                left: 0,
                right: 0,
                child: const Divider(height: 1),
              ),
            for (final placement in g.items)
              Positioned.fromRect(
                key: ValueKey(placement.slot.id),
                rect: g.rect(
                  placement.slot.time,
                  lane: placement.lane,
                  count: placement.count,
                ),
                child: _Block(placement.slot, edit, enabled),
              ),
            if (preview != null &&
                validRange(preview) &&
                g.days.contains(preview.day))
              Positioned.fromRect(
                rect: g.rect(preview),
                child: IgnorePointer(
                  child: ColoredBox(
                    color: context.colors.primary.withValues(alpha: .26),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Text(
                        '${clock(preview.start)}–${clock(preview.end)}',
                        maxLines: 1,
                        style: context.type.labelSmall,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.related,
          children: [
            if (narrow)
              Wrap(
                spacing: Desk.micro,
                runSpacing: Desk.micro,
                children: [
                  for (final day in days)
                    ChoiceChip(
                      label: Text(
                        weekday(context, day).substring(0, 3),
                        semanticsLabel: weekday(context, day),
                      ),
                      selected: selected == day,
                      onSelected: saving ? null : (_) => grid.selectDay(day),
                    ),
                ],
              )
            else
              labels,
            SizedBox(
              height: (MediaQuery.sizeOf(context).height * .64).clamp(320, 840),
              child: Scrollbar(
                controller: c.scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: c.scroll,
                  child: SizedBox(
                    height: g.height,
                    child: Row(
                      children: [
                        SizedBox(
                          width: axis,
                          child: Stack(
                            children: [
                              for (var m = g.first; m < g.last; m += 30)
                                Positioned(
                                  top: g.top(m) + Desk.micro,
                                  left: 0,
                                  child: Text(
                                    clock(m),
                                    style: context.type.bodySmall?.copyWith(
                                      color: context.colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: edit ? _gestures(c, g, canvas) : canvas,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _gestures(PeriodTimelineController c, WeekGeometry g, Widget canvas) =>
      GestureDetector(
        supportedDevices: const {
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
        },
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: (e) => c.start(g, e.localPosition),
        onPanUpdate: (e) => c.update(e.localPosition),
        onPanEnd: (_) => c.finish(),
        onPanCancel: c.cancel,
        child: GestureDetector(
          supportedDevices: const {PointerDeviceKind.touch},
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (e) => c.start(g, e.localPosition),
          onLongPressMoveUpdate: (e) => c.update(e.localPosition),
          onLongPressEnd: (_) => c.finish(),
          onLongPressCancel: c.cancel,
          child: canvas,
        ),
      );
}

class _Block extends LView<PeriodTimelineController> {
  const _Block(this.slot, this.editable, this.enabled);
  final PeriodSlot slot;
  final bool editable, enabled;
  @override
  Widget buildView(BuildContext context, PeriodTimelineController controller) {
    final c = controller;
    final color = context.colors;
    final focused = c.focused(slot);
    final name = displaySlot(context, slot.label);
    final details = [
      name,
      rangeLabel(context, slot.time),
      if (!slot.rest && !slot.teaching)
        context.t('Sans enseignement', 'Non-teaching'),
    ].join(' · ');
    final bg = slot.rest
        ? color.surfaceContainerLow
        : slot.teaching
        ? color.selectionFill
        : color.surfaceContainerHighest;
    final style = context.type.bodySmall?.copyWith(
      color: slot.rest ? color.onSurfaceVariant : color.onSurface,
      fontWeight: slot.rest ? FontWeight.w400 : FontWeight.w600,
    );
    final face = Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Desk.tagRadius),
          side: focused
              ? BorderSide(color: color.primary, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          canRequestFocus: editable,
          onFocusChange: (value) => c.focus(slot, value),
          // Keep keyboard focus while a resize is being saved. The controller
          // rejects new edits until Rust acknowledges the previous change.
          onTap: editable ? () => c.edit(slot) : null,
          borderRadius: BorderRadius.circular(Desk.tagRadius),
          child: LayoutBuilder(
            builder: (context, box) {
              final line = MediaQuery.textScalerOf(context).scale(19);
              return Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Desk.micro,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (box.maxHeight >= line)
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style,
                            ),
                          if (box.maxHeight >= line * 2.6)
                            Text(
                              '${clock(slot.time.start)}–${clock(slot.time.end)}',
                              style: context.type.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (editable && box.maxHeight > line * 1.4)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: Desk.micro),
                        child: SizedBox(
                          height: 2,
                          width: Desk.inset,
                          child: ColoredBox(color: color.outline),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
    return Semantics(
      label: details,
      button: editable,
      onTap: enabled ? () => c.edit(slot) : null,
      excludeSemantics: true,
      child: Tooltip(
        message: details,
        child: CallbackShortcuts(
          bindings: !enabled
              ? {}
              : {
                  const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                      c.adjust(slot, -5),
                  const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                      c.adjust(slot, 5),
                  const SingleActivator(
                    LogicalKeyboardKey.arrowUp,
                    shift: true,
                  ): () =>
                      c.adjust(slot, -5, shift: true),
                  const SingleActivator(
                    LogicalKeyboardKey.arrowDown,
                    shift: true,
                  ): () =>
                      c.adjust(slot, 5, shift: true),
                  const SingleActivator(LogicalKeyboardKey.delete): () =>
                      c.remove(slot),
                  const SingleActivator(LogicalKeyboardKey.escape): c.cancel,
                },
          child: face,
        ),
      ),
    );
  }
}
