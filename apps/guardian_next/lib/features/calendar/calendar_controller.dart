import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_shared/edaya_shared.dart';
import '../../app/school_time.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import 'models/calendar_session.dart';
import 'models/school_event.dart';

enum CalendarView { timetable, events }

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
  final _sessions = LxVar<List<CalendarSession>>(const [], isSensitive: true);
  late final sessions = _sessions.asReadable;
  final _events = LxVar<List<SchoolEvent>>(const [], isSensitive: true);
  late final events = _events.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    own(
      _studentContext.classGroupId.stream.listen((_) {
        unawaited(loadCalendarData());
      }),
    );
    own(
      _studentContext.activeStudent.stream.listen((_) {
        unawaited(loadCalendarData());
      }),
    );
    own(
      _studentContext.isEnrolled.stream.listen((_) {
        unawaited(loadCalendarData());
      }),
    );
    own(
      _academicYear.selectedYearId.stream.listen((_) {
        unawaited(loadCalendarData());
      }),
    );
    own(
      weekStart.stream.listen((_) {
        unawaited(loadCalendarData());
      }),
    );

    unawaited(loadCalendarData());
  }

  DataStatus get dataStatus {
    if (isBusy.value && sessions.value.isEmpty && events.value.isEmpty) {
      return DataStatus.loading;
    }
    if (errorMessage.value.isNotEmpty &&
        sessions.value.isEmpty &&
        events.value.isEmpty) {
      return DataStatus.error;
    }
    if (_studentContext.activeStudent.value == null) {
      return DataStatus.empty;
    }
    if (!_studentContext.isEnrolled.value &&
        sessions.value.isEmpty &&
        events.value.isEmpty) {
      return DataStatus.empty;
    }
    return DataStatus.ready;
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
    _sessions.value = const [];
    _events.value = const [];
    if (studentId == null || yearId == null) {
      _sessions.value = const [];
      _events.value = const [];
      _errorMessage.value = '';
      return;
    }

    _errorMessage.value = '';
    await runLatestOrNull('loadCalendarData', (task) async {
      final client = _schoolClient();
      if (!isCurrent()) return;
      final range = planningDateRangeForWeek(requestedWeek);
      Object? sessionsError;
      Object? eventsError;

      try {
        final occurrences = await fetchStudentTimetableOccurrences(
          client,
          studentId,
          range: range,
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        _sessions.value = occurrences
            .map(
              (occurrence) => CalendarSession.fromOccurrence(
                occurrence,
                timeZone: _studentContext.schoolTimeZone.value,
              ),
            )
            .toList(growable: false);
      } on api.ApiError catch (error) {
        if (!isCurrent()) return;
        sessionsError = error;
        _sessions.value = const [];
      } on Object catch (error) {
        if (!isCurrent()) return;
        sessionsError = error;
        _sessions.value = const [];
      }

      try {
        final eventRows = await client.calendarEvents.list(
          academicYearScope(yearId),
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        _events.value = eventRows
            .map(SchoolEvent.fromJson)
            .toList(growable: false);
      } on api.ApiError catch (error) {
        if (!isCurrent()) return;
        eventsError = error;
        _events.value = const [];
      } on Object catch (error) {
        if (!isCurrent()) return;
        eventsError = error;
        _events.value = const [];
      }

      if (sessionsError != null && eventsError != null) {
        _errorMessage.value = systemL10n().couldNotLoadCalendar(
          sessionsError.toString(),
        );
      } else {
        _errorMessage.value = '';
      }
    });
  }
}
