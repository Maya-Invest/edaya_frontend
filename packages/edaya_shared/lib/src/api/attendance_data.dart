import 'package:edaya_api_client/edaya_api_client.dart';

import '../common/utils/entity_query.dart';

/// Attendance records of a timetable occurrence. Only lessons take a call;
/// assessments have no attendance of their own.
Future<List<Map<String, dynamic>>> listAttendanceForOccurrence(
  EntityResource attendance, {
  required String kind,
  required String occurrenceId,
}) async {
  if (kind != 'lesson') return const [];
  return attendance.list(attendanceForLesson(occurrenceId));
}
