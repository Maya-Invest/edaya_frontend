import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../context/teacher_context_controller.dart';
import 'day_timeline.dart';
import 'live_calendar_controller.dart';
import 'session_history_page.dart';

/// The teacher's week in every class, and the lessons behind it.
class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) => TeacherPage(
    title: context.tr.navAgenda,
    child: WorkspaceTabs(
      values: const ['schedule', 'history'],
      labels: [
        context.tr.workspaceSchedule,
        words(context, 'Cours passés', 'Past lessons'),
      ],
      children: const [_Week(), SessionHistoryPage()],
    ),
  );
}

class _Week extends LView<LiveCalendarController> {
  const _Week();

  @override
  Widget buildView(BuildContext context, LiveCalendarController controller) {
    final teacher = context.levit.find<TeacherContextController>();
    final now = teacher.schoolTime(SchoolClock.of(LScope.of(context)).read());
    final week = controller.weekStart.value;
    final selected = controller.selectedDay.value;
    final sessions = controller.sessions.value;
    final day = controller.sessionsForSelectedDay;
    final error = controller.errorMessage.value;
    bool cancelled(String? status) =>
        {'canceled', 'cancelled'}.contains(status);
    MobileDayMark mark(DateTime date) {
      final held = sessions.where(
        (s) =>
            !cancelled(s.status) &&
            isSameCalendarDay(teacher.schoolTime(s.startsAt), date),
      );
      if (held.any((s) => s.kind != 'lesson')) return MobileDayMark.assessment;
      return held.isEmpty ? MobileDayMark.none : MobileDayMark.lessons;
    }

    Future<void> pick() async {
      final picked = await showWorkspaceDatePicker(
        context: context,
        initialDate: selected,
        firstDate: DateTime(2018),
        lastDate: DateTime(2035),
      );
      if (picked != null) controller.goToDate(picked);
    }

    void shift(int days) => controller.goToDate(
      DateTime(selected.year, selected.month, selected.day + days),
    );
    final distance = distanceText(context, selected, now);
    return MobilePage(
      storageKey: const PageStorageKey('agenda'),
      onRefresh: controller.loadCalendarData,
      top: MobileWeekStrip(
        days: [
          for (var i = 0; i < 7; i++)
            DateTime(week.year, week.month, week.day + i),
        ],
        selected: selected,
        today: now,
        markOf: mark,
        markLabel: (mark) => switch (mark) {
          MobileDayMark.none => null,
          MobileDayMark.lessons => words(context, 'cours', 'lessons'),
          MobileDayMark.assessment => words(
            context,
            'évaluation',
            'assessment',
          ),
          MobileDayMark.closed => context.tr.noSchool,
        },
        onSelected: controller.goToDate,
        onPreviousWeek: () => shift(-7),
        onNextWeek: () => shift(7),
        onPickDate: pick,
        pickDateLabel: context.tr.chooseDate,
      ),
      children: [
        MobileSectionTitle(
          title:
              '${toBeginningOfSentence(dayText(context, selected))} · $distance',
        ),
        if (error.isNotEmpty) ...[
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: error,
            action: context.tr.retry,
            onAction: controller.loadCalendarData,
          ),
          const SizedBox(height: 12),
        ],
        if (controller.isBusy.value && sessions.isEmpty)
          const LinearProgressIndicator()
        else if (day.isEmpty && error.isEmpty)
          MobileNote(
            icon: Icons.event_available_outlined,
            text: words(
              context,
              'Pas de cours ce jour.',
              'No lessons this day.',
            ),
          )
        else
          DayTimeline(
            sessions: day,
            now: now,
            schoolTime: teacher.schoolTime,
            work: controller.work.value,
            onOpen: (session) =>
                context.push('/session/${Uri.encodeComponent(session.id)}'),
          ),
      ],
    );
  }
}
