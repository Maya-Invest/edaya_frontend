import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_shared/edaya_shared.dart';
import '../../app/school_time.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import 'models/calendar_session.dart';
import 'models/school_event.dart';

enum CalendarView { timetable, events }

typedef _Week = ({List<CalendarSession> sessions, List<SchoolEvent> events});

class CalendarController extends LevitController with LevitTasksMixin {
  CalendarController({
    required StudentContextController studentContext,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
    SchoolClock clock = const SchoolClock(),
  }) : _studentContext = studentContext,
       _academicYear = academicYear,
       _schoolClient = schoolClient,
       _weekStart = LxVar(
         startOfWeek(
           defaultCalendarDay(
             atSchool(clock.read(), studentContext.schoolTimeZone.value),
           ),
         ),
       ),
       _selectedDay = LxVar(
         defaultCalendarDay(
           atSchool(clock.read(), studentContext.schoolTimeZone.value),
         ),
       );

  final StudentContextController _studentContext;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _schoolClient;

  int _loadGeneration = 0;

  @override
  Future<void> onClose() async {
    _loadGeneration++;
    await super.onClose();
  }

  final _view = LxVar(CalendarView.timetable);
  late final view = _view.asReadable;
  final LxVar<DateTime> _weekStart;
  late final weekStart = _weekStart.asReadable;
  void changeWeekStart(DateTime next) => _weekStart.value = next;
  final LxVar<DateTime> _selectedDay;
  late final selectedDay = _selectedDay.asReadable;
  final _week = LxVar<LxStatus<_Week>>(LxIdle(), isSensitive: true);
  late final sessions = lxComputed(
    () => _week.value.lastValue?.sessions ?? const <CalendarSession>[],
    isSensitive: true,
  );
  late final events = lxComputed(
    () => _week.value.lastValue?.events ?? const <SchoolEvent>[],
    isSensitive: true,
  );
  late final errorMessage = lxComputed(
    () => _week.value.failure(systemL10n().couldNotLoadCalendar),
  );

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(
        () => (
          _studentContext.activeStudentId,
          _academicYear.selectedYearId.value,
          weekStart.value,
        ),
        isSensitive: true,
      ),
      (_) => loadCalendarData(),
    );

    unawaited(loadCalendarData());
  }

  DataStatus get dataStatus {
    final read = _week.value.dataStatus(
      (week) => week.sessions.isEmpty && week.events.isEmpty,
    );
    if (read != DataStatus.empty) return read;
    return _studentContext.activeStudent.value == null ||
            !_studentContext.isEnrolled.value
        ? DataStatus.empty
        : DataStatus.ready;
  }

  String get emptyMessage {
    final l10n = systemL10n();
    if (_studentContext.activeStudent.value == null) {
      if (_studentContext.linkedStudentsResolved.value &&
          !_studentContext.hasLinkedStudents) {
        return l10n.noChildrenLinkedYet;
      }
      return l10n.selectStudentToViewCalendar;
    }
    if (!_studentContext.isEnrolled.value) {
      return l10n.studentNotEnrolledForYear;
    }
    if (view.value == CalendarView.timetable) {
      return l10n.noClassesScheduledForDay;
    }
    return l10n.noSchoolEventsForPeriod;
  }

  List<CalendarSession> get sessionsForSelectedDay => _daySessions.value;
  late final _daySessions = lxComputed(() {
    final day = selectedDay.value;
    return sessions.value.where((session) => session.occursOn(day)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }, isSensitive: true);

  List<SchoolEvent> get eventsForSelectedDay => _dayEvents.value;
  late final _dayEvents = lxComputed(() {
    final day = selectedDay.value;
    return events.value.where((event) => event.occursOn(day)).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
  }, isSensitive: true);

  List<DateTime> get weekDays {
    final start = weekStart.value;
    return List.generate(7, (index) => start.add(Duration(days: index)));
  }

  void selectView(CalendarView nextView) {
    _view.value = nextView;
  }

  void selectDay(DateTime day) {
    _selectedDay.value = DateTime(day.year, day.month, day.day);
  }

  void shiftWeek(int deltaWeeks) {
    final nextWeek = weekStart.value.add(Duration(days: 7 * deltaWeeks));
    Levit.batch(() {
      _weekStart.value = nextWeek;
      _selectedDay.value = nextWeek;
    });
  }

  Future<void> loadCalendarData() async {
    final generation = ++_loadGeneration;
    final studentId = _studentContext.activeStudentId;
    final requestedWeek = weekStart.value;
    final yearId = _academicYear.selectedYearId.value;

    bool isCurrent() =>
        generation == _loadGeneration &&
        studentId == _studentContext.activeStudentId &&
        yearId == _academicYear.selectedYearId.value &&
        requestedWeek == weekStart.value;
    if (studentId == null || yearId == null) {
      _week.value = LxIdle();
      return;
    }

    _week.value = LxWaiting();
    await runLatestOrNull('loadCalendarData', (task) async {
      final client = _schoolClient().cancelledBy(task.cancelled);
      if (!isCurrent()) return;
      final range = planningDateRangeForWeek(requestedWeek);
      var sessions = const <CalendarSession>[];
      (Object, StackTrace)? failure;
      try {
        final occurrences = await fetchStudentTimetableOccurrences(
          client,
          studentId,
          range: range,
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        sessions = occurrences
            .map(
              (occurrence) => CalendarSession.fromOccurrence(
                occurrence,
                timeZone: _studentContext.schoolTimeZone.value,
              ),
            )
            .toList(growable: false);
        // Lessons show as soon as they are known; the events join them.
        _week.value = LxWaiting.retained((
          sessions: sessions,
          events: const [],
        ));
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (!isCurrent()) return;
        failure = (error, stack);
      }

      var events = const <SchoolEvent>[];
      try {
        final rows = await client.calendarEvents.list(
          academicYearScope(yearId),
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        events = rows.map(SchoolEvent.fromJson).toList(growable: false);
      } on Object {
        task.throwIfCancelled();
        if (!isCurrent()) return;
        if (failure case (final error, final stack)) {
          _week.value = LxError(error, stack);
          return;
        }
      }
      _week.value = LxSuccess((sessions: sessions, events: events));
    }, metadata: personalTask);
  }
}
