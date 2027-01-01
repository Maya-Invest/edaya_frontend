/// A materialized timetable occurrence (lesson or assessment).
class TimetableOccurrence {
  const TimetableOccurrence({
    required this.id,
    required this.kind,
    required this.title,
    required this.subjectLabel,
    required this.startsAt,
    required this.endsAt,
    required this.classGroupId,
    this.classSubjectId,
    this.status,
    this.teacherName,
    this.room,
  });

  final String id;
  final String kind;
  final String title;
  final String subjectLabel;
  final DateTime startsAt;
  final DateTime endsAt;
  final String classGroupId;
  final String? classSubjectId;
  final String? status;
  final String? teacherName;

  /// Where it takes place, when the school says so.
  final String? room;
}
