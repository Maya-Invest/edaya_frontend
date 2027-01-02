import 'package:edaya_shared/src/demo/school_clock.dart';
import 'package:edaya_api_client/edaya_api_client.dart';

import '../common/models/timetable_occurrence.dart';
import '../common/utils/date_time_parse.dart';

class PlanningDateRange {
  const PlanningDateRange({required this.startDate, required this.endDate});

  final String startDate;
  final String endDate;
}

PlanningDateRange defaultPlanningDateRange([DateTime? reference]) {
  final ref = (reference ?? SchoolClock.now()).toUtc();
  final start = DateTime.utc(ref.year, ref.month - 6, ref.day);
  final end = DateTime.utc(ref.year, ref.month + 6, ref.day);
  return PlanningDateRange(
    startDate: _toDateKey(start),
    endDate: _toDateKey(end),
  );
}

PlanningDateRange planningDateRangeForWeek(DateTime weekStart) {
  final start = weekStart.subtract(const Duration(days: 7));
  final end = weekStart.add(const Duration(days: 13));
  return PlanningDateRange(
    startDate: _toDateKey(start),
    endDate: _toDateKey(end),
  );
}

String _toDateKey(DateTime date) {
  final utc = DateTime.utc(date.year, date.month, date.day);
  return utc.toIso8601String().substring(0, 10);
}

/// Teacher-scoped projection already supplies authorized events and display labels.
Future<List<TimetableOccurrence>> fetchTeacherTimetableOccurrences(
  SchoolClient client,
  String teacherId, {
  required PlanningDateRange range,
}) async {
  final timetable = await client.getTeacherTimetable({
    'teacherId': teacherId,
    'startDate': range.startDate,
    'endDate': range.endDate,
  });
  final events = (timetable['events'] as List? ?? const []).cast<Map>();
  return events
      .where(
        (event) => event['kind'] == 'lesson' || event['kind'] == 'assessment',
      )
      .map((event) {
        final startsAt = parseApiDateTime(event['startsAt']);
        final endsAt = parseApiDateTime(event['endsAt']);
        if (startsAt == null || endsAt == null) {
          throw const FormatException('Timetable event has invalid dates');
        }
        return TimetableOccurrence(
          id: event['id'] as String,
          kind: event['kind'] as String,
          title: event['title'] as String,
          subjectLabel: (event['subjectLabel'] ?? event['title']) as String,
          startsAt: startsAt,
          endsAt: endsAt,
          classGroupId: event['classGroupId'] as String,
          classSubjectId: event['classSubjectId'] as String?,
          status: event['status'] as String?,
          teacherName: event['teacherName'] as String?,
        );
      })
      .toList();
}

/// Student participation is resolved by the server across historical class placements.
Future<List<TimetableOccurrence>> fetchStudentTimetableOccurrences(
  SchoolClient client,
  String studentId, {
  PlanningDateRange? range,
}) async {
  final dates = range ?? defaultPlanningDateRange();
  final timetable = await client.getStudentTimetable({
    'studentId': studentId,
    'startDate': dates.startDate,
    'endDate': dates.endDate,
  });
  return studentTimetableOccurrences(
    timetable['events'] as List<dynamic>? ?? const [],
  );
}

List<TimetableOccurrence> studentTimetableOccurrences(List<dynamic> events) {
  return events
      .whereType<Map<String, dynamic>>()
      .where(
        (row) =>
            row['status'] != 'cancelled' &&
            (row['kind'] == 'lesson' || row['kind'] == 'assessment'),
      )
      .map(
        (event) => TimetableOccurrence(
          id: event['id'] as String,
          kind: event['kind'] as String,
          title: event['title'] as String,
          subjectLabel: (event['subjectLabel'] ?? event['title']) as String,
          startsAt: parseApiDateTime(event['startsAt'])!,
          endsAt: parseApiDateTime(event['endsAt'])!,
          classGroupId: event['classGroupId'] as String,
          classSubjectId: event['classSubjectId'] as String?,
          status: event['status'] as String?,
          teacherName: event['teacherName'] as String?,
          room: event['room'] as String?,
        ),
      )
      .toList();
}
