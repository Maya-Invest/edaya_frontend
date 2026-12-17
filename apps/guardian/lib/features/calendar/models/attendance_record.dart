import 'package:edaya_shared/edaya_shared.dart';

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.occurrenceId,
    required this.occurrenceKind,
    required this.date,
    required this.status,
    required this.justificationStatus,
    this.reason,
  });

  static bool isSupported(Map<String, dynamic> json) =>
      json['activitySessionId'] == null;

  /// A record's date and lesson live on its attendance [sheet]; without the
  /// sheet they are read from the deterministic sheet id
  /// (`lesson:<lessonSessionId>` or `daily:<classGroupId>:<YYYY-MM-DD>`).
  factory AttendanceRecord.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? sheet,
  }) {
    final sheetId = json['sheetId'] as String?;
    final date = parseApiDateTime(
      sheet?['date'] ?? json['date'] ?? _dailyDateOfSheet(sheetId),
    );
    if (date == null) {
      throw FormatException('Attendance ${json['id']} has invalid date');
    }

    final lessonSessionId =
        sheet?['lessonSessionId'] as String? ??
        lessonSessionIdOfSheet(sheetId) ??
        json['lessonSessionId'] as String?;
    final assessmentId = json['assessmentId'] as String?;
    if (!isSupported(json))
      throw const FormatException('Retired attendance anchor');
    final legacySessionId = json['sessionId'] as String?;

    final occurrenceId =
        lessonSessionId ?? assessmentId ?? legacySessionId ?? '';
    final occurrenceKind = occurrenceId.isEmpty
        ? 'daily'
        : assessmentId != null
        ? 'assessment'
        : 'lesson';

    return AttendanceRecord(
      id: json['id'] as String,
      occurrenceId: occurrenceId,
      occurrenceKind: occurrenceKind,
      // Attendance dates denote a school calendar day, not a device instant.
      date: DateTime.utc(date.year, date.month, date.day),
      status: json['status'] as String? ?? 'absent',
      justificationStatus: json['justificationStatus'] as String? ?? 'none',
      reason: json['reason'] as String?,
    );
  }

  final String id;
  final String occurrenceId;
  final String occurrenceKind;
  final DateTime date;
  final String status;
  final String justificationStatus;
  final String? reason;
}

String? _dailyDateOfSheet(String? sheetId) {
  if (sheetId == null || !sheetId.startsWith('daily:')) return null;
  return sheetId.substring(sheetId.lastIndexOf(':') + 1);
}
