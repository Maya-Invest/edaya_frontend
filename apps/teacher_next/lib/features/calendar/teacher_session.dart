import 'package:edaya_shared/edaya_shared.dart';

class TeacherSession {
  const TeacherSession({
    required this.id,
    required this.title,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    required this.classGroupId,
    required this.classLabel,
    required this.subjectLabel,
    this.classSubjectId,
    this.status,
  });

  factory TeacherSession.fromOccurrence(
    TimetableOccurrence occurrence, {
    required String classLabel,
  }) {
    return TeacherSession(
      id: occurrence.id,
      title: occurrence.title,
      kind: occurrence.kind,
      startsAt: occurrence.startsAt,
      endsAt: occurrence.endsAt,
      classGroupId: occurrence.classGroupId,
      classLabel: classLabel,
      subjectLabel: occurrence.subjectLabel,
      classSubjectId: occurrence.classSubjectId,
      status: occurrence.status,
    );
  }

  final String id;
  final String title;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final String classGroupId;
  final String classLabel;
  final String subjectLabel;
  final String? classSubjectId;
  final String? status;
}

/// Current session plus the next, or the next two when between lessons.
List<TeacherSession> homeLessonPreview(
  Iterable<TeacherSession> entries, {
  required DateTime now,
  required DateTime Function(DateTime) schoolTime,
  required Iterable<String> classIds,
}) {
  final eligible =
      entries
          .where(
            (session) =>
                session.kind == 'lesson' &&
                classIds.contains(session.classGroupId) &&
                !{'canceled', 'cancelled'}.contains(session.status) &&
                isSameCalendarDay(
                  schoolTime(session.startsAt),
                  schoolTime(now),
                ) &&
                session.endsAt.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final current = eligible.where((s) => !s.startsAt.isAfter(now)).lastOrNull;
  return [
    ?current,
    ...eligible
        .where((s) => s.startsAt.isAfter(now))
        .take(current == null ? 2 : 1),
  ];
}
