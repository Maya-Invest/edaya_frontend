import 'package:levit_flutter/utilities.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import '../calendar/models/calendar_session.dart';

List<CalendarSession> homeSessionPreview(
  Iterable<CalendarSession> sessions,
  DateTime now,
) {
  final rows =
      sessions
          .where(
            (s) =>
                !{'canceled', 'cancelled'}.contains(s.status) &&
                s.endsAt.isAfter(now) &&
                s.startsAt.year == now.year &&
                s.startsAt.month == now.month &&
                s.startsAt.day == now.day,
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final current = rows.where((s) => !s.startsAt.isAfter(now)).lastOrNull;
  return [
    ?current,
    ...rows.where((s) => s.startsAt.isAfter(now)).take(current == null ? 2 : 1),
  ];
}

class DashboardController extends LevitController with LevitTimeMixin {
  DashboardController({
    required this.client,
    required this.studentId,
    required this.yearId,
    required this.schoolId,
    this.timeZone = 'UTC',
    this.classGroupId,
    this.useWorkspaceQuery = const bool.fromEnvironment(
      'EDAYA_GUARDIAN_HOME_QUERY',
    ),
  });
  final bool useWorkspaceQuery;
  final SchoolClient client;
  final String studentId, yearId, schoolId, timeZone;
  final String? classGroupId;
  final _sessions = LxVar<List<CalendarSession>?>(null, isSensitive: true);
  late final sessions = _sessions.asReadable;
  final _attendance = LxVar<Map<String, String>>({}, isSensitive: true);
  late final attendance = _attendance.asReadable;
  final _highlights = LxVar<Map<String, Object?>>({}, isSensitive: true);
  late final highlights = _highlights.asReadable;
  final _highlightsRead = LxVar(false);

  /// The summaries answered at least once, even with nothing to report.
  late final highlightsRead = _highlightsRead.asReadable;
  final _errors = LxVar<Set<String>>({});
  late final errors = _errors.asReadable;
  final _now = LxVar<DateTime>(SchoolClock.now());
  late final now = _now.asReadable;
  late final tz.Location location = _location(timeZone);
  static const _sections = {
    'attendance',
    'results',
    'fees',
    'progress',
    'inbox',
    'surveys',
    'child',
  };
  bool _visible = false;
  int _generation = 0;
  Completer<void>? _cancel;
  Future<void>? _pending;
  static tz.Location _location(String zone) {
    try {
      return tz.getLocation(zone);
    } on Object {
      return tz.UTC;
    }
  }

  List<CalendarSession> get preview =>
      homeSessionPreview(sessions.value ?? [], now.value);

  void setVisible(bool visible) {
    if (visible == _visible) return;
    _visible = visible;
    _cancelRead();
    if (visible) unawaited(refresh());
  }

  void _cancelRead() {
    _generation++;
    final old = _cancel;
    if (old != null && !old.isCompleted) old.complete();
    _cancel = null;
    _pending = null;
    cancelTimer('boundary');
  }

  Future<void> refresh() {
    if (!_visible || isClosed) return Future.value();
    if (_pending != null) return _pending!;
    final generation = ++_generation;
    final cancel = Completer<void>();
    _cancel = cancel;
    final clock = tz.TZDateTime.from(SchoolClock.of(scope).read(), location);
    final previous = now.value;
    if (previous.year != clock.year ||
        previous.month != clock.month ||
        previous.day != clock.day) {
      _sessions.value = null;
      _attendance.value = {};
    }
    _now.value = clock;
    final day =
        '${clock.year.toString().padLeft(4, '0')}-${clock.month.toString().padLeft(2, '0')}-${clock.day.toString().padLeft(2, '0')}';
    bool current() => !isClosed && _visible && generation == _generation;
    final selection = {
      'studentId': studentId,
      'academicYearId': yearId,
      'day': day,
      if (classGroupId != null) 'classGroupId': classGroupId,
    };
    final home = useWorkspaceQuery && !SchoolClock.of(scope).demo
        ? client
              .getGuardianHome(selection, abortTrigger: cancel.future)
              .timeout(const Duration(seconds: 30))
        : null;
    Future<void> schedule() async {
      try {
        final events = home != null
            ? studentTimetableOccurrences((await home)['events'] as List)
            : await fetchStudentTimetableOccurrences(
                client,
                studentId,
                range: PlanningDateRange(startDate: day, endDate: day),
              ).timeout(const Duration(seconds: 30));
        if (!current()) return;
        _sessions.value = events
            .map(
              (o) => CalendarSession(
                id: o.id,
                title: o.title,
                kind: o.kind,
                startsAt: tz.TZDateTime.from(o.startsAt, location),
                endsAt: tz.TZDateTime.from(o.endsAt, location),
                classSubjectId: o.classSubjectId,
                subjectLabel: o.subjectLabel,
                status: o.status,
                teacherName: o.teacherName,
              ),
            )
            .toList();
        _errors.value = {...errors.value}..remove('sessions');
        // Keep the existing midnight timer if this result arrived the next day.
        final arrived = tz.TZDateTime.from(
          SchoolClock.of(scope).read(),
          location,
        );
        if (arrived.year == clock.year &&
            arrived.month == clock.month &&
            arrived.day == clock.day) {
          _scheduleBoundary();
        }
      } on Object {
        if (!current()) return;
        _sessions.value = null;
        _errors.value = {...errors.value, 'sessions'};
      }
    }

    Future<void> cards() async {
      try {
        final result = home != null
            ? (await home)['highlights'] as Map<String, dynamic>
            : await client
                  .getGuardianHighlights(selection, abortTrigger: cancel.future)
                  .timeout(const Duration(seconds: 30));
        if (!current()) return;
        final values = Map<String, Object?>.from(result['cards'] as Map);
        if (values['dueDate'] is String) {
          values['dueDate'] = DateTime.parse(values['dueDate'] as String);
        }
        _highlights.value = values;
        _highlightsRead.value = true;
        _attendance.value = Map<String, String>.from(
          result['attendance'] as Map,
        );
        _errors.value = {
          ...errors.value.difference(_sections),
          ...(result['unavailable'] as List).cast<String>(),
        };
      } on Object catch (error) {
        if (!current()) return;
        _attendance.value = {};
        _highlights.value = {};
        _errors.value = {...errors.value, ..._sections};
        if (error is ApiError && (error.status == 401 || error.status == 403)) {
          _sessions.value = null;
          _errors.value = {...errors.value, 'sessions'};
          _cancelRead();
        }
      }
    }

    _scheduleBoundary();
    return _pending = Future.wait([schedule(), cards()])
        .then<void>((_) {})
        .whenComplete(() {
          if (current()) _pending = null;
        });
  }

  void _scheduleBoundary() {
    cancelTimer('boundary');
    if (!_visible || isClosed) return;
    final clock = tz.TZDateTime.from(SchoolClock.of(scope).read(), location);
    final midnight = tz.TZDateTime(
      location,
      clock.year,
      clock.month,
      clock.day + 1,
    );
    var next = midnight;
    for (final event in sessions.value ?? <CalendarSession>[]) {
      for (final boundary in [event.startsAt, event.endsAt]) {
        if (boundary.isAfter(clock) && boundary.isBefore(next)) {
          next = tz.TZDateTime.from(boundary, location);
        }
      }
    }
    debounce(
      'boundary',
      next.difference(clock) + const Duration(milliseconds: 20),
      () {
        if (!_visible || isClosed) return;
        if (!SchoolClock.of(scope).read().isBefore(midnight)) {
          _cancelRead();
          unawaited(refresh());
        } else {
          _now.value = tz.TZDateTime.from(
            SchoolClock.of(scope).read(),
            location,
          );
          _scheduleBoundary();
        }
      },
    );
  }

  @override
  Future<void> onClose() async {
    _visible = false;
    _cancelRead();
    await super.onClose();
  }
}
