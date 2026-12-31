import 'package:edaya_api_client/edaya_api_client.dart';
import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import 'lesson_work.dart';
import 'teacher_session.dart';

typedef _Week = ({List<TeacherSession> sessions, Map<String, LessonWork> work});

class LiveCalendarController extends LevitController with LevitTasksMixin {
  LiveCalendarController({
    required TeacherContextController teacherContext,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
    SchoolClock clock = const SchoolClock(),
  }) : _teacherContext = teacherContext,
       _academicYear = academicYear,
       _schoolClient = schoolClient {
    final now = teacherContext.schoolTime(clock.read());
    final day = DateTime(now.year, now.month, now.day);
    _selectedDay.value = day;
    _weekStart.value = startOfWeek(day);
  }

  final TeacherContextController _teacherContext;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _schoolClient;

  final _weekStart = LxVar(startOfWeek(SchoolClock.now()));
  late final weekStart = _weekStart.asReadable;
  final _selectedDay = LxVar(SchoolClock.now());
  late final selectedDay = _selectedDay.asReadable;
  final _week = LxVar<LxStatus<_Week>>(LxIdle(), isSensitive: true);
  late final LxReadable<List<TeacherSession>> sessions = lxComputed(
    () => _week.value.lastValue?.sessions ?? const <TeacherSession>[],
    isSensitive: true,
  );

  /// The roll and logbook of lessons already over, by lesson.
  late final work = lxComputed(
    () => _week.value.lastValue?.work ?? const <String, LessonWork>{},
    isSensitive: true,
  );
  late final loading = lxComputed(() => _week.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _week.value.failure(systemL10n().couldNotLoadCalendar),
  );

  @override
  void onInit() {
    super.onInit();
    // The workspace registers Agenda lazily. Home only needs today’s preview.
    scheduleMicrotask(() {
      if (!isClosed) unawaited(loadCalendarData());
    });

    LxWorker(
      lxComputed(
        () => (
          _teacherContext.selection?.schoolId,
          _academicYear.selectedYearId.value,
          _teacherContext.teacherId.value,
          _teacherContext.isLoading.value,
          _teacherContext.assignedClasses.value,
          _teacherContext.schoolTimeZone.value,
        ),
        isSensitive: true,
      ),
      (_) => loadCalendarData(),
    );
  }

  List<TeacherSession> get sessionsForSelectedDay {
    final day = selectedDay.value;
    return sessions.value
        .where(
          (session) => isSameCalendarDay(
            _teacherContext.schoolTime(session.startsAt),
            day,
          ),
        )
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  TeacherSession? sessionById(String id) =>
      sessions.value.where((session) => session.id == id).firstOrNull;

  bool _explicitDay = false;
  void goToDate(DateTime day) {
    _explicitDay = true;
    final calendarDay = DateTime(day.year, day.month, day.day);
    final week = startOfWeek(calendarDay);
    final sameWeek = week == weekStart.value;
    Levit.batch(() {
      _weekStart.value = week;
      _selectedDay.value = calendarDay;
    });
    if (!sameWeek) unawaited(loadCalendarData());
  }

  int _loadGeneration = 0;
  String? _selectionKey;
  Future<void> loadCalendarData() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    bool stale() => isClosed || generation != _loadGeneration;

    final workspace = _teacherContext.selection;
    final teacherId = _teacherContext.teacherId.value;
    final selectionKey = workspace == null
        ? null
        : '${workspace.schoolId}/${workspace.academicYearId}/$teacherId';
    if (selectionKey != _selectionKey) {
      _selectionKey = selectionKey;
      _week.value = LxIdle();
    }
    if (workspace == null ||
        teacherId == null ||
        _teacherContext.isLoading.value)
      return;
    final now = _teacherContext.schoolTime(SchoolClock.of(scope).read());
    if (!_explicitDay) {
      final day = DateTime(now.year, now.month, now.day);
      _selectedDay.value = day;
      _weekStart.value = startOfWeek(day);
    }
    final range = planningDateRangeForWeek(weekStart.value);
    final labels = {
      for (final group in _teacherContext.assignedClasses.value)
        group.id: group.label,
    };
    _week.value = LxWaiting.fromPrevious(_week.value);
    await runLatestOrNull('loadCalendarData', (task) async {
      if (stale()) return;
      try {
        final client = _schoolClient().cancelledBy(task.cancelled);
        final occurrences = await fetchTeacherTimetableOccurrences(
          client,
          teacherId,
          range: range,
        );
        task.throwIfCancelled();
        if (stale()) return;
        final sessions = [
          for (final event in occurrences)
            TeacherSession.fromOccurrence(
              event,
              classLabel: labels[event.classGroupId] ?? event.classGroupId,
            ),
        ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
        if (weekStart.value.isAfter(now)) {
          _week.value = LxSuccess((sessions: sessions, work: work.value));
          return;
        }
        _week.value = LxWaiting((sessions: sessions, work: work.value));
        // The week stays readable when what is left to do cannot be told.
        try {
          final past = await readPastLessons(
            client,
            teacherId: teacherId,
            yearId: workspace.academicYearId,
            from: DateTime.parse(range.startDate),
            to: DateTime.parse(range.endDate),
            classes: _teacherContext.assignedClasses.value,
          );
          task.throwIfCancelled();
          if (stale()) return;
          _week.value = LxSuccess((
            sessions: sessions,
            work: {for (final lesson in past) lesson.session.id: lesson.work},
          ));
        } on ApiError {
          task.throwIfCancelled();
          if (stale()) return;
          _week.value = LxSuccess((sessions: sessions, work: const {}));
        }
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (stale()) return;
        _week.value = LxError.fromPrevious(error, stack, _week.value);
      }
    }, metadata: personalTask);
  }
}
