import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/guardian_words.dart';
import '../../app/school_time.dart';
import '../../app/when.dart';
import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_mappers.dart';
import '../../mock/mock_store.dart';
import '../context/academic_year_controller.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import 'calendar_controller.dart';
import 'models/calendar_session.dart';
import 'models/school_event.dart';
import 'session_history_page.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) => WorkspaceTabs(
    values: const ['schedule', 'history'],
    labels: [
      context.tr.workspaceSchedule,
      words(context, 'Présences', 'Attendance'),
    ],
    children: [
      prototypeIsLive(context)
          ? const _LiveCalendarPage()
          : const _MockCalendarPage(),
      const SessionHistoryPage(),
    ],
  );
}

class _MockCalendarPage extends LScopedView<StoreBoundController> {
  const _MockCalendarPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;
    final days = List.generate(7, store.dateForWeekDay);
    return _Agenda(
      days: days,
      selected: store.selectedCalendarDate,
      now: SchoolClock.now(),
      sessions: [
        for (final day in days)
          ...store.sessionsForDay(day).map(calendarSessionFromMock),
      ],
      events: store.eventsForSelectedDay.map(schoolEventFromMock).toList(),
      onSelected: store.selectCalendarDate,
      onPicked: store.selectCalendarDate,
      onPreviousWeek: store.goToPreviousWeek,
      onNextWeek: store.goToNextWeek,
    );
  }
}

class _LiveCalendarPage extends LScopedView<CalendarController> {
  const _LiveCalendarPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<CalendarController>(
      () => CalendarController(
        clock: SchoolClock.of(scope),
        studentContext: scope.find<StudentContextController>(),
        academicYear: scope.find<AcademicYearController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, CalendarController controller) {
    // Subscribe under LScopedView autoWatch (child widgets alone do not).
    controller.isBusy.value;
    controller.weekStart.value;
    controller.view.value;
    final error = controller.errorMessage.value;
    void pick(DateTime day) {
      controller.selectDay(day);
      controller.changeWeekStart(startOfWeek(day));
    }

    return _Agenda(
      days: controller.weekDays,
      selected: controller.selectedDay.value,
      now: atSchool(
        SchoolClock.of(LScope.of(context)).read(),
        context.levit.find<StudentContextController>().schoolTimeZone.value,
      ),
      sessions: controller.sessions.value,
      events: controller.events.value,
      onSelected: controller.selectDay,
      onPicked: pick,
      onPreviousWeek: () => controller.shiftWeek(-1),
      onNextWeek: () => controller.shiftWeek(1),
      onRefresh: controller.loadCalendarData,
      instead: switch (controller.dataStatus) {
        DataStatus.loading => const LinearProgressIndicator(),
        DataStatus.error => MobileNote(
          icon: Icons.cloud_off_outlined,
          text: error.isEmpty ? context.tr.couldNotLoadTheCalendar : error,
          action: context.tr.retry,
          onAction: controller.loadCalendarData,
        ),
        DataStatus.empty => MobileNote(
          icon: Icons.event_available_outlined,
          text: controller.emptyMessage,
        ),
        DataStatus.ready => null,
      },
    );
  }
}

/// The week on the frame, marked where something happens; under it, the whole
/// chosen day.
class _Agenda extends StatelessWidget {
  const _Agenda({
    required this.days,
    required this.selected,
    required this.now,
    required this.sessions,
    required this.events,
    required this.onSelected,
    required this.onPicked,
    required this.onPreviousWeek,
    required this.onNextWeek,
    this.onRefresh,
    this.instead,
  });

  final List<DateTime> days;
  final DateTime selected, now;

  /// Everything in the visible week.
  final List<CalendarSession> sessions;
  final List<SchoolEvent> events;
  final ValueChanged<DateTime> onSelected, onPicked;
  final VoidCallback onPreviousWeek, onNextWeek;
  final Future<void> Function()? onRefresh;

  /// Shown in place of the day while there is nothing to trust.
  final Widget? instead;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(selected.year, selected.month, selected.day),
      firstDate: DateTime(2018),
      lastDate: DateTime(2035),
    );
    if (picked != null) onPicked(picked);
  }

  MobileDayMark _mark(DateTime day) {
    if (events.any((e) => e.isNonSchoolDay && e.occursOn(day))) {
      return MobileDayMark.closed;
    }
    final held = sessions.where((s) => !s.cancelled && s.occursOn(day));
    if (held.any((s) => s.assessment)) return MobileDayMark.assessment;
    return held.isEmpty ? MobileDayMark.none : MobileDayMark.lessons;
  }

  @override
  Widget build(BuildContext context) => MobilePage(
    storageKey: const PageStorageKey('agenda'),
    onRefresh: onRefresh,
    top: MobileWeekStrip(
      days: days,
      selected: selected,
      today: now,
      markOf: _mark,
      markLabel: (mark) => switch (mark) {
        MobileDayMark.none => null,
        MobileDayMark.lessons => words(context, 'cours', 'lessons'),
        MobileDayMark.assessment => words(context, 'évaluation', 'assessment'),
        MobileDayMark.closed => context.tr.noSchool,
      },
      onSelected: onSelected,
      onPreviousWeek: onPreviousWeek,
      onNextWeek: onNextWeek,
      onPickDate: () => _pick(context),
      pickDateLabel: words(context, 'Choisir une date', 'Choose a date'),
    ),
    children: [
      _heading(context),
      ?instead,
      if (instead == null) ..._day(context),
    ],
  );

  Widget _heading(BuildContext context) {
    final theme = Theme.of(context);
    final held = sessions
        .where((s) => !s.cancelled && s.occursOn(selected))
        .toList();
    final away = daysUntil(selected, now);
    final near = away.abs() <= 1;
    final summary = [
      if (near) toBeginningOfSentenceCase(distanceText(context, selected, now)),
      if (held.isNotEmpty) ...[
        words(
          context,
          '${held.length} cours',
          '${held.length} ${held.length == 1 ? 'lesson' : 'lessons'}',
        ),
        hoursText(
          context,
          held.map((s) => s.startsAt).reduce((a, b) => a.isBefore(b) ? a : b),
          held.map((s) => s.endsAt).reduce((a, b) => a.isAfter(b) ? a : b),
        ),
      ],
    ].join(' · ');
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            toBeginningOfSentenceCase(
              DateFormat.MMMMEEEEd(context.tr.localeName).format(selected),
            ),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: MobileText.section,
            ),
          ),
        ),
        if (summary.isNotEmpty)
          Text(
            summary,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: MobileText.detail,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
    final back = away == 0
        ? null
        : TextButton.icon(
            onPressed: () => onPicked(DateTime(now.year, now.month, now.day)),
            icon: const Icon(Icons.today_outlined, size: 20),
            label: Text(words(context, 'Aujourd’hui', 'Today')),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: mobileLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, ?back],
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(child: title),
                  ?back,
                ],
              ),
            ),
    );
  }

  List<Widget> _day(BuildContext context) {
    final colors = MobileColors.of(context);
    final today = events.where((e) => e.occursOn(selected)).toList();
    final closed = today.where((e) => e.isNonSchoolDay).firstOrNull;
    final other = today.where((e) => !e.isNonSchoolDay).toList();
    final lessons = sessions.where((s) => s.occursOn(selected)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    if (today.isEmpty && lessons.isEmpty) return [_empty(context)];
    return [
      if (closed != null) ...[
        MobileCard(
          padding: EdgeInsets.zero,
          color: colors.dangerSoft,
          borderColor: colors.dangerSoft,
          child: MobileRow(
            icon: Icons.event_busy_outlined,
            iconColor: colors.danger,
            title: '${context.tr.noSchool} · ${closed.title}',
            subtitle: closed.description,
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (other.isNotEmpty) ...[
        MobileRows(
          children: [
            for (final event in other)
              MobileRow(
                icon: Icons.event_outlined,
                iconColor: colors.info,
                title: event.title,
                subtitle: [
                  event.kindLabel(context.tr),
                  if ((event.description ?? '').isNotEmpty) event.description!,
                ].join(' · '),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      LessonTimeline(
        sessions: lessons,
        now: now,
        onOpen: (session) => context.push(
          '/session/${Uri.encodeComponent(session.id)}',
          extra: session.kind,
        ),
      ),
    ];
  }

  /// An empty day points to the next one with something on it.
  Widget _empty(BuildContext context) {
    final next =
        sessions
            .where((s) => !s.cancelled && daysUntil(s.startsAt, selected) > 0)
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final first = next.firstOrNull;
    return MobileNote(
      icon: Icons.event_available_outlined,
      text: words(context, 'Aucun cours ce jour.', 'No lessons this day.'),
      action: first == null
          ? words(context, 'Semaine suivante', 'Next week')
          : words(
              context,
              'Voir ${dayText(context, first.startsAt)}',
              'See ${dayText(context, first.startsAt)}',
            ),
      onAction: first == null ? onNextWeek : () => onSelected(first.startsAt),
    );
  }
}
