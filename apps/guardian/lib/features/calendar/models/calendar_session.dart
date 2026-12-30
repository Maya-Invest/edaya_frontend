import 'package:edaya_shared/edaya_shared.dart';

import '../../../app/school_time.dart';

class CalendarSession {
  const CalendarSession({
    required this.id,
    required this.title,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    this.classSubjectId,
    this.subjectLabel,
    this.status,
  });

  factory CalendarSession.fromOccurrence(
    TimetableOccurrence occurrence, {
    required String timeZone,
  }) {
    return CalendarSession(
      id: occurrence.id,
      title: occurrence.title,
      kind: occurrence.kind,
      startsAt: atSchool(occurrence.startsAt, timeZone),
      endsAt: atSchool(occurrence.endsAt, timeZone),
      classSubjectId: occurrence.classSubjectId,
      subjectLabel: occurrence.subjectLabel,
      status: occurrence.status,
    );
  }

  final String id;
  final String title;
  final String kind;

  /// On the school's clock.
  final DateTime startsAt;
  final DateTime endsAt;
  final String? classSubjectId;
  final String? subjectLabel;
  final String? status;

  bool occursOn(DateTime day) => isSameCalendarDay(startsAt, day);
}
