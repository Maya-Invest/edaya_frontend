import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/when.dart';
import '../../app/words.dart';
import '../../design/components/class_badge.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import 'day_timeline.dart';
import 'lesson_work.dart';

/// Lessons already given, in every class, with what is left to finish.
class SessionHistoryPage extends StatelessWidget {
  const SessionHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final teacher = context.levit.find<TeacherContextController>();
    final years = context.levit.find<AcademicYearController>();
    final year = years.years.value
        .where((y) => y['id'] == years.selectedYearId.value)
        .firstOrNull;
    final teacherId = teacher.teacherId.value;
    if (year == null || teacherId == null) {
      return MobilePage(
        children: [
          MobileNote(icon: Icons.history, text: context.tr.workspaceNoHistory),
        ],
      );
    }
    return _History(
      key: ValueKey((teacher.selection?.schoolId, year['id'], teacherId)),
      teacherId: teacherId,
      year: year,
      teacher: teacher,
    );
  });
}

class _History extends LScopedView<SessionHistoryController> {
  const _History({
    super.key,
    required this.teacherId,
    required this.year,
    required this.teacher,
  });

  final String teacherId;
  final Map<String, dynamic> year;
  final TeacherContextController teacher;

  @override
  void onConfigureScope(LevitScope scope) {
    final client = scope.find<SchoolClientFactory>();
    scope.put<SessionHistoryController>(
      () => SessionHistoryController(
        clock: SchoolClock.of(scope),
        year: year,
        read: (range) => client().getTeacherSessionHistory({
          ...range,
          'teacherId': teacherId,
        }),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SessionHistoryController controller) =>
      _HistoryView(controller: controller, teacher: teacher);
}

class _HistoryView extends StatefulWidget {
  const _HistoryView({required this.controller, required this.teacher});

  final SessionHistoryController controller;
  final TeacherContextController teacher;

  @override
  State<_HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<_HistoryView> {
  String? _classId;
  bool? _todo;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final controller = widget.controller, teacher = widget.teacher;
    final classes = teacher.assignedClasses.value;
    final todo =
        _todo ??
        GoRouterState.of(context).uri.queryParameters['show'] == 'todo';
    final lessons = [
      for (final lesson in pastLessons({
        'entries': controller.entries.value,
      }, classes))
        if ((_classId == null || lesson.session.classGroupId == _classId) &&
            (!todo || lesson.work.unfinished))
          lesson,
    ];
    final now = teacher.schoolTime(SchoolClock.of(LScope.of(context)).read());
    DateTime? previous;
    final groups = <DateTime, List<PastLesson>>{};
    for (final lesson in lessons) {
      final start = teacher.schoolTime(lesson.session.startsAt);
      if (previous == null || !isSameCalendarDay(previous, start)) {
        previous = DateTime(start.year, start.month, start.day);
      }
      (groups[previous] ??= []).add(lesson);
    }
    return MobilePage(
      storageKey: const PageStorageKey('history'),
      onRefresh: controller.refresh,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilterChip(
              key: const ValueKey('history-todo'),
              label: Text(words(context, 'À compléter', 'To finish')),
              selected: todo,
              onSelected: (value) => setState(() => _todo = value),
            ),
            if (classes.length > 1)
              for (final c in classes)
                FilterChip(
                  label: Text(c.label),
                  selected: _classId == c.id,
                  onSelected: (value) =>
                      setState(() => _classId = value ? c.id : null),
                ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.busy.value) const LinearProgressIndicator(),
        if (controller.error.value)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: words(
              context,
              'Les cours passés sont indisponibles.',
              'Past lessons are unavailable.',
            ),
            action: context.tr.retry,
            onAction: controller.load,
          ),
        if (!controller.busy.value &&
            !controller.error.value &&
            lessons.isEmpty)
          MobileNote(
            icon: todo ? Icons.task_alt : Icons.history,
            tone: todo ? MobileTone.success : MobileTone.neutral,
            text: todo
                ? words(
                    context,
                    'Rien à compléter sur cette période.',
                    'Nothing left to finish in this period.',
                  )
                : context.tr.workspaceNoHistory,
          ),
        for (final MapEntry(key: day, value: rows) in groups.entries) ...[
          MobileSectionTitle(
            title:
                '${toBeginningOfSentence(dayText(context, day))} · ${distanceText(context, day, now)}',
          ),
          MobileRows(
            children: [
              for (final (:session, :work) in rows)
                MobileRow(
                  key: ValueKey('history-${session.id}'),
                  leading: ClassBadge(session.classLabel),
                  title: session.title.isEmpty
                      ? session.subjectLabel
                      : session.title,
                  subtitle: hoursText(
                    context,
                    teacher.schoolTime(session.startsAt),
                    teacher.schoolTime(session.endsAt),
                  ),
                  below: work.unfinished
                      ? Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: unfinishedWork(context, work),
                        )
                      : null,
                  onTap: () async {
                    await context.push(
                      Uri(
                        pathSegments: ['', 'session', session.id],
                        queryParameters:
                            work.roll != false && work.logbook == false
                            ? {'tab': 'logbook'}
                            : null,
                      ).toString(),
                    );
                    if (mounted) await controller.refresh();
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (controller.hasMore.value)
          Align(
            child: TextButton(
              onPressed: controller.busy.value ? null : controller.load,
              child: Text(context.tr.workspaceLoadOlder),
            ),
          ),
      ],
    );
  });
}
