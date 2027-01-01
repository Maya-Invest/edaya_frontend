import 'package:edaya_shared/edaya_shared.dart';

import '../../../app/school_time.dart';

class CalendarSession {
  const CalendarSession({
    required this.id,
    required this.title,
    required this.kind,
    required this.startsAt,
    required this.endsAt,

    this.subjectLabel,
    this.status,
    this.teacherName,
    this.room,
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

      subjectLabel: occurrence.subjectLabel,
      status: occurrence.status,
      teacherName: occurrence.teacherName,
      room: occurrence.room,
    );
  }

  CalendarSession taughtBy(String? teacher, String? place) => CalendarSession(
    id: id,
    title: title,
    kind: kind,
    startsAt: startsAt,
    endsAt: endsAt,
    subjectLabel: subjectLabel,
    status: status,
    teacherName: teacher,
    room: place,
  );

  final String id;
  final String title;
  final String kind;

  /// On the school's clock.
  final DateTime startsAt;
  final DateTime endsAt;

  final String? subjectLabel;
  final String? status;
  final String? teacherName;
  final String? room;

  String get subject => subjectLabel ?? title;
  bool get assessment => kind == 'assessment';
  bool get cancelled => {'canceled', 'cancelled'}.contains(status);

  bool occursOn(DateTime day) => isSameCalendarDay(startsAt, day);
}
