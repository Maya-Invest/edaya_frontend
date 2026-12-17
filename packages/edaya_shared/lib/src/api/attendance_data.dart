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

Map<String, dynamic> attendanceRecordPayload({
  required String kind,
  required String occurrenceId,
  required String studentId,
  required String attendanceId,
  required String status,
  required String createdAt,
  String? reason,
  String? notes,
}) {
  return {
    'id': attendanceId,
    'studentId': studentId,
    'status': status,
    'createdAt': createdAt,
    ...attendanceAnchorPayload(kind: kind, occurrenceId: occurrenceId),
    if (reason != null && reason.isNotEmpty) 'reason': reason,
    if (notes != null && notes.isNotEmpty) 'notes': notes,
  };
}

Map<String, dynamic> attendanceAnchorPayload({
  required String kind,
  required String occurrenceId,
}) {
  return switch (kind) {
    'assessment' => {'assessmentId': occurrenceId},
    'lesson' => {'lessonSessionId': occurrenceId},
    _ => throw UnsupportedError('Unsupported attendance occurrence'),
  };
}
