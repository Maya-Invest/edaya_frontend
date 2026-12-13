import 'package:edaya_api_client/edaya_api_client.dart';
import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../live/entity_queries.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../session/session_logbook_logic.dart';
import 'teacher_session.dart';

class LiveCalendarController extends LevitController
    with LevitReactiveTasksMixin {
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
  final _sessions = LxVar<List<TeacherSession>>(const []);
  late final sessions = _sessions.asReadable;
  final _todaySessions = LxVar<List<TeacherSession>>(const []);
  late final todaySessions = _todaySessions.asReadable;
  final _attendanceCompletionBySessionId =
      LxVar<Map<String, SessionAttendanceCompletion>>({});
  late final attendanceCompletionBySessionId =
      _attendanceCompletionBySessionId.asReadable;
  final _logbookCompleteBySessionId = LxVar<Map<String, bool>>({});
  late final logbookCompleteBySessionId =
      _logbookCompleteBySessionId.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();
    // The workspace registers Agenda lazily. Home only needs today’s preview.
    scheduleMicrotask(() {
      if (!isClosed) unawaited(loadCalendarData());
    });

    for (final subscription in [
      _teacherContext.teacherId.stream,
      _teacherContext.assignedClasses.stream,
      _teacherContext.activeAssignmentId.stream,
      _teacherContext.taughtClassSubjectIds.stream,
      _teacherContext.isLoading.stream,
      _academicYear.selectedYearId.stream,
      _teacherContext.schoolTimeZone.stream,
      weekStart.stream,
    ]) {
      own(
        subscription.listen((_) {
          if (!isClosed) unawaited(loadCalendarData());
        }),
      );
    }
  }

  CalendarSessionFocus get todayFocus => resolveCalendarSessionFocus(
    sessions: todaySessions.value,
    schoolTime: _teacherContext.schoolTime,
    now: SchoolClock.of(scope).read(),
  );

  List<TeacherSession> get sessionsForSelectedDay {
    final day = selectedDay.value;
    return sessions.value
        .where(
          (session) =>
              isSameCalendarDay(
                _teacherContext.schoolTime(session.startsAt),
                day,
              ) &&
              _teacherContext.visibleClassGroupIds.contains(
                session.classGroupId,
              ),
        )
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  List<TeacherSession> get incompleteAttendanceSessions {
    final lessonSessions = todayFocus.todaySessions
        .where((session) => session.kind == 'lesson')
        .toList();
    return sessionsWithIncompleteAttendance(
      todayLessonSessions: lessonSessions,
      completionBySessionId: attendanceCompletionBySessionId.value,
    );
  }

  List<TeacherSession> get incompleteLogbookSessions {
    final now = SchoolClock.of(scope).read();
    return todayFocus.todaySessions.where((session) {
      if (session.kind != 'lesson' || session.endsAt.isAfter(now)) {
        return false;
      }
      return !(logbookCompleteBySessionId.value[session.id] ?? false);
    }).toList();
  }

  TeacherSession? sessionById(String id) {
    for (final session in [...todaySessions.value, ...sessions.value]) {
      if (session.id == id) {
        return session;
      }
    }
    return null;
  }

  void selectDay(DateTime day) {
    _selectedDay.value = DateTime(day.year, day.month, day.day);
  }

  bool _explicitDay = false;
  void goToDate(DateTime day) {
    _explicitDay = true;
    final calendarDay = DateTime(day.year, day.month, day.day);
    _weekStart.value = startOfWeek(calendarDay);
    _selectedDay.value = calendarDay;
  }

  bool _matchesSelection(TeacherSession session) =>
      session.classGroupId == _teacherContext.activeAssignment?.classGroupId &&
      session.classSubjectId ==
          _teacherContext.activeAssignment?.classSubjectId;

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
        : '${workspace.schoolId}/${workspace.academicYearId}/$teacherId/${_teacherContext.activeAssignmentId.value}';
    if (selectionKey != _selectionKey) {
      _selectionKey = selectionKey;
      _sessions.value = const [];
      _todaySessions.value = const [];
      _attendanceCompletionBySessionId.value = const {};
      _logbookCompleteBySessionId.value = const {};
      _errorMessage.value = '';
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
    _errorMessage.value = '';
    await runLatestOrNull('loadCalendarData', (task) async {
      if (stale()) return;
      try {
        final client = _schoolClient();
        Future<List<TeacherSession>> read(PlanningDateRange dates) async {
          final occurrences = await fetchTeacherTimetableOccurrences(
            client,
            teacherId,
            range: dates,
          );
          return [
              for (final event in occurrences)
                TeacherSession.fromOccurrence(
                  event,
                  classLabel: labels[event.classGroupId] ?? event.classGroupId,
                ),
            ].where(_matchesSelection).toList()
            ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
        }

        final week = await read(range);
        task.throwIfCancelled();
        if (stale()) return;
        _sessions.value = week;
        // The teacher query uses UTC calendar dates. Cover both sides of local midnight.
        final utcDay = now.toUtc();
        String key(DateTime d) => d.toIso8601String().substring(0, 10);
        final todayRange = PlanningDateRange(
          startDate: key(utcDay.subtract(const Duration(days: 1))),
          endDate: key(utcDay.add(const Duration(days: 1))),
        );
        final coversToday =
            range.startDate.compareTo(todayRange.startDate) <= 0 &&
            range.endDate.compareTo(todayRange.endDate) >= 0;
        final candidates = coversToday ? week : await read(todayRange);
        task.throwIfCancelled();
        if (stale()) return;
        final today = candidates
            .where(
              (s) => isSameCalendarDay(
                _teacherContext.schoolTime(s.startsAt),
                now,
              ),
            )
            .toList();
        _todaySessions.value = today;
        await Future.wait([
          _loadTodayAttendanceCompletion(today, stale),
          _loadTodayLogbookCompletion(today, stale),
        ]);
        task.throwIfCancelled();
      } on Object catch (error) {
        if (stale()) return;
        _errorMessage.value = systemL10n().couldNotLoadCalendar('$error');
      }
    });
  }

  Future<void> _loadTodayAttendanceCompletion(
    List<TeacherSession> loadedSessions,
    bool Function() stale,
  ) async {
    final lessonSessions = loadedSessions
        .where((session) => session.kind == 'lesson')
        .toList();
    if (lessonSessions.isEmpty) {
      _attendanceCompletionBySessionId.value = const {};
      return;
    }

    final client = _schoolClient();
    final academicYearId = _academicYear.selectedYearId.value;
    final completionBySessionId = <String, SessionAttendanceCompletion>{};

    for (final session in lessonSessions) {
      try {
        final enrollmentRows = await client.enrollments.list(
          activeEnrollmentsForClass(
            session.classGroupId,
            academicYearId: academicYearId,
          ),
        );
        final attendanceRows = await listAttendanceForOccurrence(
          client.attendance,
          kind: session.kind,
          occurrenceId: session.id,
        );
        completionBySessionId[session.id] = SessionAttendanceCompletion(
          sessionId: session.id,
          recordedCount: attendanceRows.length,
          totalCount: enrollmentRows.length,
        );
      } on Object {
        continue;
      }
    }

    if (!stale())
      _attendanceCompletionBySessionId.value = completionBySessionId;
  }

  Future<void> _loadTodayLogbookCompletion(
    List<TeacherSession> loadedSessions,
    bool Function() stale,
  ) async {
    final now = SchoolClock.of(scope).read();
    final endedLessons = loadedSessions
        .where(
          (session) => session.kind == 'lesson' && !session.endsAt.isAfter(now),
        )
        .toList();
    if (endedLessons.isEmpty) {
      _logbookCompleteBySessionId.value = const {};
      return;
    }

    final client = _schoolClient();
    final completeBySessionId = <String, bool>{};
    for (final session in endedLessons) {
      try {
        final lesson = await client.lessonSessions.get(session.id);
        completeBySessionId[session.id] = sessionNoteIndicatesComplete(
          lesson['sessionNote'] as String?,
        );
      } on Object {
        completeBySessionId[session.id] = false;
      }
    }
    if (!stale()) _logbookCompleteBySessionId.value = completeBySessionId;
  }
}
