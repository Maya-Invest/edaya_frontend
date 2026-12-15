import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/models/workspace.dart';

const marks = ['present', 'absent', 'late'];

class Occurrence {
  const Occurrence.daily(this.group, String value)
    : date = value,
      lesson = null;
  const Occurrence.lesson(this.group, String value)
    : lesson = value,
      date = null;
  final String group;
  final String? date, lesson;
  String get key => lesson == null ? 'daily:$group:$date' : 'lesson:$lesson';
  Json get json => lesson == null
      ? {'kind': 'daily', 'classGroupId': group, 'date': date}
      : {'kind': 'lesson', 'lessonSessionId': lesson};
  Json get anchor =>
      lesson == null ? {'attendanceId': key} : {'lessonSessionId': lesson};
}

class AttendanceCall {
  AttendanceCall(this.occurrence, Json result)
    : submitted = result['submitted'],
      version = result['version'],
      students = rows(result['students']),
      official = {
        for (final row in rows(result['records']))
          row['studentId'] as String: row,
      },
      draft = {
        for (final row in rows(result['entries']))
          row['studentId'] as String: row,
      } {
    if (result['key'] != occurrence.key ||
        ids.length != students.length ||
        official.values.any(
          (r) => r['sheetId'] != null && r['sheetId'] != occurrence.key,
        )) {
      throw ApiError(403, null);
    }
  }
  final Occurrence occurrence;
  final bool submitted;
  final int version;
  final List<Json> students;
  final Map<String, Json> draft, official;
  Set<String> get ids => students.map((s) => s['id'] as String).toSet();
  Map<String, String> get statuses => {
    for (final e in (submitted ? official : draft).entries)
      if (ids.contains(e.key)) e.key: e.value['status'] as String,
  };
}

/// A fresh read protects roster membership and preserves unrelated marks and
/// notes. A retry of a partial correction skips changes already committed.
class AttendanceWriter {
  AttendanceWriter(this.work, {this.gradeOf});
  final Workspace work;
  final String? Function(String)? gradeOf;
  final _requests = <String, String>{};
  bool allowed(String permission, String group) => work
      .scopes(permission)
      .any(
        (scope) => switch (scope) {
          SchoolGrantScope() => true,
          ClassGroupGrantScope(:final classGroupId) => classGroupId == group,
          GradeLevelGrantScope(:final gradeLevelId) =>
            gradeOf?.call(group) == gradeLevelId,
          AllGrantScope(:final grain) =>
            grain == GrantGrain.classGroup || grain == GrantGrain.gradeLevel,
          _ => false,
        },
      );

  bool readable(String group) => const [
    'ATTENDANCE_READ',
    'ATTENDANCE_RECORD',
    'ATTENDANCE_MANAGE',
  ].any((p) => allowed(p, group));

  Future<AttendanceCall> read(Occurrence occurrence) async {
    if (occurrence.lesson == null &&
        SchoolDates.parse(occurrence.date!) == null) {
      throw ApiError(404, null);
    }
    return AttendanceCall(
      occurrence,
      await work.client.getAttendanceCall({'occurrence': occurrence.json}),
    );
  }

  Future<void> save(
    Occurrence occurrence,
    Map<String, String> changes,
    bool Function() active, {
    bool creating = false,
    Set<String>? expectedRoster,
  }) async {
    final group = occurrence.group;
    bool allowedNow() => active() && allowed('ATTENDANCE_RECORD', group);
    if (!allowedNow() ||
        changes.isEmpty ||
        !changes.values.every(marks.contains)) {
      throw ApiError(403, null);
    }
    final call = await read(occurrence);
    final roster = call.ids;
    if (!allowedNow()) return;
    if (!roster.containsAll(changes.keys) ||
        expectedRoster != null &&
            (expectedRoster.length != roster.length ||
                !expectedRoster.containsAll(roster))) {
      throw ApiError(409, null);
    }
    Future<void> write(Json body, Future<Json> Function(Json) command) async {
      final key = jsonEncode(body);
      final request = _requests.putIfAbsent(key, newUuid);
      await command({...body, 'requestId': request});
      _requests.remove(key);
    }

    if (call.submitted) {
      if (creating) throw ApiError(409, null);
      for (final e in changes.entries) {
        final record = call.official[e.key];
        if (record == null) throw ApiError(409, null);
        if (record['status'] == e.value) continue;
        if (!allowedNow() || !allowed('ATTENDANCE_VALIDATE', group)) {
          throw ApiError(403, null);
        }
        await write({
          'recordId': record['id'],
          'expectedVersion': record['workflowVersion'],
          'status': e.value,
        }, work.client.correctAttendanceMark);
      }
      return;
    }
    final entries = [
      for (final id in roster)
        if (changes.containsKey(id) || call.draft.containsKey(id))
          {
            ...?call.draft[id],
            'studentId': id,
            'status': changes[id] ?? call.draft[id]!['status'],
          },
    ];
    if (creating && entries.length != roster.length) throw ApiError(409, null);
    await write(
      {
        'occurrence': occurrence.json,
        'expectedVersion': call.version,
        'entries': entries,
      },
      entries.length == roster.length
          ? work.client.submitAttendance
          : work.client.saveAttendanceDraft,
    );
  }
}
