/// Shared attendance call commands: one family for staff and teachers.
///
/// A call is named by its occurrence: a lesson, or one class on one calendar
/// day. Before submission marks are a draft; after submission a mark changes
/// through a correction.
abstract final class AttendanceCallCommands {
  static const getCall = 'get-attendance-call';
  static const saveDraft = 'save-attendance-draft';
  static const submit = 'submit-attendance';
  static const arrival = 'record-attendance-arrival';
  static const departure = 'record-attendance-departure';
}

Map<String, dynamic> lessonAttendanceOccurrence(String lessonSessionId) => {
  'kind': 'lesson',
  'lessonSessionId': lessonSessionId,
};

/// [date] is the class's calendar day, `YYYY-MM-DD`.
Map<String, dynamic> dailyAttendanceOccurrence(
  String classGroupId,
  String date,
) => {'kind': 'daily', 'classGroupId': classGroupId, 'date': date};

/// Attendance sheets have deterministic ids; records point at them with `sheetId`.
String lessonAttendanceSheetId(String lessonSessionId) =>
    'lesson:$lessonSessionId';

/// The lesson an attendance record belongs to, read from its sheet id.
String? lessonSessionIdOfSheet(String? sheetId) =>
    sheetId != null && sheetId.startsWith('lesson:')
    ? sheetId.substring('lesson:'.length)
    : null;

const _legacyCommands = {
  'save-teacher-attendance-draft': AttendanceCallCommands.saveDraft,
  'submit-teacher-attendance': AttendanceCallCommands.submit,
  'record-teacher-attendance-arrival': AttendanceCallCommands.arrival,
  'record-teacher-attendance-departure': AttendanceCallCommands.departure,
};

/// Rewrites an outbox payload queued by a build that used the teacher-named
/// attendance commands: the command takes its shared name and the body's
/// `anchor` becomes `occurrence`. The request id is kept, so a replay of a
/// request that already committed is still recognised by the server.
/// Other payloads are returned unchanged.
Map<String, dynamic> upgradeLegacyAttendancePayload(
  Map<String, dynamic> payload,
) {
  final shared = _legacyCommands[payload['command']];
  if (shared == null) return payload;
  final body = payload['body'];
  return {
    ...payload,
    'command': shared,
    if (body is Map)
      'body': {
        for (final entry in body.entries)
          if (entry.key == 'anchor')
            'occurrence': entry.value
          else
            entry.key as String: entry.value,
      },
  };
}
