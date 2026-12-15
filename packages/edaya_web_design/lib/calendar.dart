import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:syncfusion_flutter_calendar/calendar.dart';

import 'foundations.dart';

/// The caller supplies civil dates in one named zone, authorized occurrences
/// and localized labels. Split spanning events at midnight before rendering.
@immutable
class DeskEvent {
  const DeskEvent({
    required this.id,
    required this.day,
    required this.title,
    required this.detail,
    this.blockTitle,
    this.tone = DeskTone.info,
    this.startMinute,
    this.endMinute,
    this.pointMinute,
    this.interactive = true,
  }) : assert(
         (startMinute == null && endMinute == null) ||
             (startMinute != null &&
                 endMinute != null &&
                 pointMinute == null &&
                 startMinute >= 0 &&
                 startMinute < endMinute &&
                 endMinute <= 1440),
       ),
       assert(pointMinute == null || (pointMinute >= 0 && pointMinute < 1440));

  final String id, title, detail;

  /// Optional compact heading. The agenda and tooltip keep the full title.
  final String? blockTitle;
  final DateTime day;
  final DeskTone tone;
  final int? startMinute, endMinute;

  /// A deadline has an exact time but occupies no time on the grid.
  final int? pointMinute;
  final bool interactive;

  String time(String allDay) => startMinute != null
      ? '${_clock(startMinute!)} – ${_clock(endMinute!)}'
      : pointMinute != null
      ? _clock(pointMinute!)
      : allDay;
}

String _clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

enum DeskCalendarView { month, week }

/// A drop requests a date change. Only the host can confirm and save it.
typedef DeskCalendarMove = ({
  bool Function(DeskEvent) canDrag,
  bool Function(DeskEvent, DateTime) canDrop,
  void Function(DeskEvent, DateTime) request,
});

typedef DeskCalendarLabels = ({
  String month,
  String week,
  String today,
  String allDay,
  String empty,
  String previousWeek,
  String nextWeek,
  String Function(int) count,
});

/// Controlled calendar. The host owns the current day, view, timezone,
/// filtering, commands, focus restoration on inspection and data loading.
class DeskCalendar extends StatelessWidget {
  const DeskCalendar({
    super.key,
    required this.selected,
    required this.today,
    required this.zone,
    required this.view,
    required this.labels,
    required this.events,
    required this.onSelect,
    this.onView,
    this.onPickDate,
    this.move,
    required this.onOpen,
  });
  final DateTime selected, today;
  final String zone;
  final DeskCalendarView view;
  final DeskCalendarLabels labels;
  final List<DeskEvent> events;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DeskCalendarView>? onView;
  final VoidCallback? onPickDate;
  final DeskCalendarMove? move;
  final ValueChanged<DeskEvent> onOpen;

  static DateTime shift(DateTime day, DeskCalendarView view, int delta) {
    if (view == DeskCalendarView.week) {
      return DateUtils.addDaysToDate(day, 7 * delta);
    }
    final first = DateTime(day.year, day.month + delta);
    return DateTime(
      first.year,
      first.month,
      math.min(day.day, DateUtils.getDaysInMonth(first.year, first.month)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = MaterialLocalizations.of(context);
    final month = view == DeskCalendarView.month;
    final anchor = month ? DateTime(selected.year, selected.month) : selected;
    final first = DateUtils.addDaysToDate(anchor, 1 - anchor.weekday);
    final index = <DateTime, List<DeskEvent>>{};
    for (final event in events) {
      (index[DateUtils.dateOnly(event.day)] ??= []).add(event);
    }
    for (final items in index.values) {
      items.sort((a, b) {
        final order = (a.startMinute ?? a.pointMinute ?? -1).compareTo(
          b.startMinute ?? b.pointMinute ?? -1,
        );
        return order != 0 ? order : a.id.compareTo(b.id);
      });
    }
    final current = index[DateUtils.dateOnly(selected)] ?? const <DeskEvent>[];
    final heading = month
        ? locale.formatMonthYear(selected)
        : '${locale.formatMediumDate(first)} – ${locale.formatMediumDate(DateUtils.addDaysToDate(first, 6))} · ${DateUtils.addDaysToDate(first, 6).year}';
    return LayoutBuilder(
      builder: (context, box) {
        final large = MediaQuery.textScalerOf(context).scale(14) > 16;
        final timeline = !month && box.maxWidth >= Desk.weekWidth && !large;
        final side = month && box.maxWidth >= Desk.monthSplit && !large;
        final agenda = _agenda(context, current);
        final dates = large || box.maxWidth < 280
            ? _largeDates(context, index)
            : _calendar(context, index, timeline);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.group,
          children: [
            if (onPickDate == null)
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(heading, style: theme.textTheme.titleLarge),
              ),
            Wrap(
              spacing: Desk.related,
              runSpacing: Desk.related,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (onPickDate != null)
                  Semantics(
                    liveRegion: true,
                    child: OutlinedButton.icon(
                      onPressed: onPickDate,
                      icon: const Icon(
                        Icons.calendar_month_outlined,
                        size: Desk.icon,
                      ),
                      label: Text(heading),
                    ),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: month
                          ? locale.previousMonthTooltip
                          : labels.previousWeek,
                      onPressed: () => onSelect(shift(selected, view, -1)),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Flexible(
                      child: OutlinedButton(
                        onPressed: () => onSelect(today),
                        child: Text(labels.today),
                      ),
                    ),
                    IconButton(
                      tooltip: month
                          ? locale.nextMonthTooltip
                          : labels.nextWeek,
                      onPressed: () => onSelect(shift(selected, view, 1)),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                if (onView != null)
                  Wrap(
                    spacing: Desk.related,
                    runSpacing: Desk.related,
                    children: [
                      for (final mode in DeskCalendarView.values)
                        ChoiceChip(
                          label: Text(
                            mode == DeskCalendarView.month
                                ? labels.month
                                : labels.week,
                          ),
                          showCheckmark: true,
                          selected: view == mode,
                          onSelected: (_) => onView!(mode),
                        ),
                    ],
                  ),
                Text(zone, style: theme.textTheme.bodySmall),
              ],
            ),
            if (side)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: dates),
                  const SizedBox(width: Desk.section),
                  Expanded(flex: 2, child: agenda),
                ],
              )
            else ...[
              dates,
              agenda,
            ],
          ],
        );
      },
    );
  }

  Widget _calendar(
    BuildContext context,
    Map<DateTime, List<DeskEvent>> index,
    bool timed,
  ) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final locale = MaterialLocalizations.of(context);
    final month = view == DeskCalendarView.month;
    final weeks = month ? 6 : 1;
    final anchor = month
        ? DateTime(selected.year, selected.month)
        : DateUtils.addDaysToDate(selected, 1 - selected.weekday);
    final occurrences = <Object, DeskEvent>{};
    final appointments = <Appointment>[];
    for (final event in events) {
      if (timed && event.startMinute == null) continue;
      final date = event.day;
      // The key contains the day for multi-day slices of one occurrence.
      final id = (event.id, date.year, date.month, date.day);
      occurrences[id] = event;
      DateTime at(int minute) =>
          DateTime(date.year, date.month, date.day, 0, minute);
      appointments.add(
        Appointment(
          id: id,
          subject: event.title,
          notes: event.detail,
          startTime: at(event.startMinute ?? 0),
          endTime: at(event.endMinute ?? 1439),
          isAllDay: event.startMinute == null,
          color: c.tone(event.tone).fill,
        ),
      );
    }
    DeskEvent? entry(Object? a) => a is Appointment ? occurrences[a.id] : null;
    void select(DateTime? date) {
      if (date != null && !DateUtils.isSameDay(date, selected)) {
        onSelect(DateUtils.dateOnly(date));
      }
    }

    final visible = List.generate(
      7,
      (i) => DateUtils.addDaysToDate(anchor, i),
    ).expand((date) => index[date] ?? const <DeskEvent>[]);
    final firstHour = visible.fold<int>(
      8,
      (v, e) => math.min(v, (e.startMinute ?? 480) ~/ 60),
    );
    final lastHour = visible.fold<int>(
      16,
      (v, e) => math.max(v, ((e.endMinute ?? 960) / 60).ceil()),
    );
    final grid = SizedBox(
      height: timed ? Desk.hour * 8 : weeks * Desk.calendarCell,
      child: SfCalendar(
        key: ValueKey((view, anchor, timed)),
        view: timed ? CalendarView.week : CalendarView.month,
        headerHeight: 0,
        viewHeaderHeight: 0,
        initialDisplayDate: month
            ? DateTime(selected.year, selected.month, 15)
            : anchor,
        firstDayOfWeek: DateTime.monday,
        viewNavigationMode: ViewNavigationMode.none,
        backgroundColor: c.surface,
        cellBorderColor: c.outlineVariant,
        todayHighlightColor: c.primary,
        todayTextStyle: theme.textTheme.labelLarge?.copyWith(
          color: c.onPrimary,
        ),
        showCurrentTimeIndicator: false,
        dataSource: _CalendarSource(appointments),
        selectionDecoration: BoxDecoration(
          border: timed ? Border.all(color: c.primary, width: 2) : null,
        ),
        monthViewSettings: MonthViewSettings(
          numberOfWeeksInView: weeks,
          dayFormat: 'EE',
          appointmentDisplayMode: MonthAppointmentDisplayMode.none,
        ),
        timeSlotViewSettings: TimeSlotViewSettings(
          startHour: firstHour.toDouble(),
          endHour: lastHour.toDouble(),
          timeIntervalHeight: Desk.hour,
          timeRulerSize: Desk.timeAxis,
          timeFormat: 'HH:mm',
          timeTextStyle: theme.textTheme.bodySmall,
          allDayPanelColor: c.surface,
        ),
        onTap: (tap) {
          if (tap.targetElement == CalendarElement.appointment) {
            final item = entry(tap.appointments?.firstOrNull);
            if (item != null && item.interactive) {
              onOpen(item);
              return;
            }
          }
          if (tap.targetElement == CalendarElement.viewHeader ||
              tap.targetElement == CalendarElement.allDayPanel) {
            select(tap.date);
          }
        },
        onSelectionChanged: (details) => select(details.date),
        monthCellBuilder: (ctx, cell) {
          final date = DateUtils.dateOnly(cell.date);
          final active = DateUtils.isSameDay(date, selected);
          final isToday = DateUtils.isSameDay(date, today);
          final amount = index[date]?.length ?? 0;
          final ink = active
              ? c.onPrimary
              : isToday
              ? c.primary
              : date.month == selected.month
              ? c.onSurface
              : c.onSurfaceVariant;
          return Semantics(
            button: true,
            selected: active,
            label: [
              locale.formatFullDate(date),
              if (isToday) labels.today,
              labels.count(amount),
            ].join(', '),
            excludeSemantics: true,
            onTap: () => onSelect(date),
            child: DecoratedBox(
              key: ValueKey(date),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.outlineVariant)),
              ),
              child: TextButton(
                onPressed: () => onSelect(date),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: EdgeInsets.zero,
                  foregroundColor: ink,
                  backgroundColor: active ? c.primary : null,
                  side: isToday && !active
                      ? BorderSide(color: c.primary)
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      locale.formatDecimal(date.day),
                      style: theme.textTheme.labelLarge?.copyWith(color: ink),
                    ),
                    const SizedBox(height: Desk.micro),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: amount > 0 ? ink : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        appointmentBuilder: (ctx, details) {
          final item = entry(details.appointments.firstOrNull);
          if (item == null || details.isMoreAppointmentRegion) {
            return Center(
              child: Text(labels.count(details.appointments.length)),
            );
          }
          final pair = c.tone(item.tone);
          final time = item.time(labels.allDay);
          final room = details.bounds.height >= 40 && item.startMinute != null;
          final timeLabel = room && details.bounds.width < 104
              ? _clock(item.startMinute!)
              : time;
          final lines = room ? (details.bounds.height >= 56 ? 3 : 2) : 1;
          final draggable = item.interactive && move?.canDrag(item) == true;
          final block = Tooltip(
            // Leave the touch long press to the draggable. Mouse hover
            // still shows the full record.
            triggerMode: draggable ? TooltipTriggerMode.manual : null,
            message: [
              time,
              item.title,
              if (item.detail.isNotEmpty) item.detail,
            ].join(' · '),
            child: Container(
              key: ValueKey((
                'appointment',
                item.id,
                DateUtils.dateOnly(item.day),
              )),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: pair.fill,
                borderRadius: BorderRadius.circular(Desk.tagRadius),
                border: Border.all(color: pair.ink.withValues(alpha: .22)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: Desk.micro),
              child: Text.rich(
                TextSpan(
                  children: [
                    if (room) TextSpan(text: '$timeLabel\n'),
                    TextSpan(
                      text: item.blockTitle ?? item.title,
                      style: TextStyle(
                        color: c.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (lines > 2 && item.detail.isNotEmpty)
                      TextSpan(text: '\n${item.detail}'),
                  ],
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: pair.ink,
                  height: 1.3,
                ),
                maxLines: lines,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
          return draggable ? _draggable(item, block) : block;
        },
      ),
    );
    // SfCalendar's default today marker follows the browser's local date.
    // Keep the header and all-day events in the caller's civil timezone.
    final week = List.generate(
      7,
      (i) => DateUtils.addDaysToDate(anchor, 1 - anchor.weekday + i),
    );
    final allDay = [
      for (final day in week)
        (index[day] ?? const <DeskEvent>[])
            .where((e) => e.startMinute == null)
            .toList(),
    ];
    Widget header(DateTime day) {
      final current = DateUtils.isSameDay(day, today);
      final active = DateUtils.isSameDay(day, selected);
      return Expanded(
        child: Semantics(
          selected: active,
          label: current ? labels.today : null,
          child: TextButton(
            key: ValueKey(('weekday', day)),
            onPressed: () => onSelect(day),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              side: current ? BorderSide(color: c.primary) : null,
              foregroundColor: active ? c.selectionInk : c.onSurface,
              backgroundColor: active ? c.selectionFill : null,
            ),
            child: Text(
              locale.formatMediumDate(day),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final calendar = Column(
      children: [
        ColoredBox(
          color: c.surfaceContainerLow,
          child: SizedBox(
            height: timed ? Desk.target : Desk.tableHead,
            child: Row(
              children: [
                if (timed) const SizedBox(width: Desk.timeAxis),
                for (final day in week)
                  if (timed)
                    header(day)
                  else
                    Expanded(
                      child: Text(
                        locale.narrowWeekdays[day.weekday % 7],
                        key: ValueKey(('day-heading', day.weekday)),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
              ],
            ),
          ),
        ),
        if (timed && allDay.any((items) => items.isNotEmpty))
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: Desk.timeAxis,
                height: Desk.target,
                child: Center(
                  child: Text(
                    visible.any((e) => e.pointMinute != null)
                        ? ''
                        : labels.allDay,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              for (final items in allDay)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final event in items)
                        Padding(
                          padding: const EdgeInsets.all(Desk.micro / 2),
                          child: TextButton(
                            key: ValueKey((
                              'all-day',
                              event.id,
                              DateUtils.dateOnly(event.day),
                            )),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Desk.micro,
                                vertical: Desk.micro,
                              ),
                              backgroundColor: c.tone(event.tone).fill,
                              foregroundColor: c.tone(event.tone).ink,
                              disabledBackgroundColor: c.tone(event.tone).fill,
                              disabledForegroundColor: c.tone(event.tone).ink,
                            ),
                            onPressed: event.interactive
                                ? () => onOpen(event)
                                : null,
                            child: Text(
                              [
                                if (event.pointMinute != null)
                                  event.time(labels.allDay),
                                event.title,
                              ].join(' · '),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        grid,
      ],
    );
    if (month || move == null) return calendar;
    // Keep the entire date column available for a date-only move, including
    // empty hours. The transparent target passes ordinary taps to SfCalendar.
    return Stack(
      children: [
        calendar,
        Positioned.fill(
          left: timed ? Desk.timeAxis : 0,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final day in week)
                Expanded(child: _target(day, const SizedBox.expand())),
            ],
          ),
        ),
      ],
    );
  }

  Widget _target(DateTime day, Widget child) {
    final action = move;
    if (action == null) return child;
    return DragTarget<DeskEvent>(
      onWillAcceptWithDetails: (d) => action.canDrop(d.data, day),
      onAcceptWithDetails: (d) => action.request(d.data, day),
      builder: (context, candidates, _) => candidates.isEmpty
          ? child
          : ColoredBox(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: .12),
              child: child,
            ),
    );
  }

  Widget _draggable(DeskEvent event, Widget child) {
    return LongPressDraggable<DeskEvent>(
      data: event,
      feedback: Material(
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.all(Desk.related),
          child: Text('${event.time(labels.allDay)} · ${event.title}'),
        ),
      ),
      child: child,
    );
  }

  Widget _largeDates(
    BuildContext context,
    Map<DateTime, List<DeskEvent>> index,
  ) {
    final locale = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (view == DeskCalendarView.month)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: labels.previousWeek,
                icon: const Icon(Icons.chevron_left),
                onPressed: () =>
                    onSelect(DateUtils.addDaysToDate(selected, -7)),
              ),
              IconButton(
                tooltip: labels.nextWeek,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => onSelect(DateUtils.addDaysToDate(selected, 7)),
              ),
            ],
          ),
        for (var offset = 1; offset <= 7; offset++)
          Builder(
            builder: (context) {
              final day = DateUtils.addDaysToDate(
                selected,
                offset - selected.weekday,
              );
              final active = DateUtils.isSameDay(day, selected);
              final c = Theme.of(context).colorScheme;
              return _target(
                day,
                Semantics(
                  selected: active,
                  child: TextButton(
                    key: ValueKey(day),
                    style: TextButton.styleFrom(
                      backgroundColor: active ? c.selectionFill : null,
                      foregroundColor: active ? c.selectionInk : c.onSurface,
                    ),
                    onPressed: () => onSelect(day),
                    child: Text(
                      '${locale.formatMediumDate(day)} · ${labels.count(index[day]?.length ?? 0)}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _agenda(BuildContext context, List<DeskEvent> items) {
    final theme = Theme.of(context);
    Widget row(DeskEvent item, Widget child) =>
        item.interactive && move?.canDrag(item) == true
        ? _draggable(item, child)
        : child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          alignment: Alignment.centerLeft,
          constraints: const BoxConstraints(minHeight: Desk.tableHead),
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              MaterialLocalizations.of(context).formatFullDate(selected),
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
        const Divider(height: 1),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Desk.group),
            child: Text(labels.empty, style: theme.textTheme.bodyMedium),
          ),
        for (final item in items) ...[
          row(
            item,
            InkWell(
              key: ValueKey(item.id),
              onTap: item.interactive ? () => onOpen(item) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Desk.micro,
                        children: [
                          Text(
                            item.time(labels.allDay),
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(item.title, style: theme.textTheme.titleMedium),
                          if (item.detail.isNotEmpty)
                            Text(
                              item.detail,
                              style: theme.textTheme.bodyMedium,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Desk.related),
                    if (item.interactive)
                      const Icon(Icons.chevron_right, size: Desk.icon),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
        ],
      ],
    );
  }
}

class _CalendarSource extends CalendarDataSource {
  _CalendarSource(List<Appointment> items) {
    appointments = items;
  }
}
