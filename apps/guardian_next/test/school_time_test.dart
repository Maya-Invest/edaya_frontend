import 'package:edaya_guardian_next/app/school_time.dart';
import 'package:edaya_guardian_next/features/calendar/models/calendar_session.dart';
import 'package:edaya_guardian_next/features/calendar/models/school_event.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('a lesson keeps the hour and day of the school', () {
    // Late evening in UTC is already the next day in Tokyo.
    final lesson = CalendarSession.fromOccurrence(
      TimetableOccurrence(
        id: 'lesson',
        kind: 'lesson',
        title: 'Maths',
        subjectLabel: 'Maths',
        startsAt: DateTime.utc(2026, 11, 9, 23).toLocal(),
        endsAt: DateTime.utc(2026, 11, 10).toLocal(),
        classGroupId: 'class',
      ),
      timeZone: 'Asia/Tokyo',
    );
    expect(lesson.startsAt.hour, 8);
    expect(lesson.endsAt.hour, 9);
    expect(lesson.occursOn(DateTime(2026, 11, 10)), isTrue);
    expect(lesson.occursOn(DateTime(2026, 11, 9)), isFalse);
  });

  test('an unknown zone falls back to UTC, like Home', () {
    final at = DateTime.utc(2026, 11, 10, 10);
    expect(atSchool(at, 'Nowhere/Land'), at);
  });

  test('a school day does not move with the device', () {
    final due = calendarDay(DateTime.parse('2026-11-20T00:00:00.000Z'));
    expect((due.year, due.month, due.day), (2026, 11, 20));
    final event = SchoolEvent.fromJson({
      'id': 'closure',
      'title': 'Fermé',
      'startDate': '2026-11-11T00:00:00.000Z',
      'endDate': '2026-11-11T00:00:00.000Z',
      'isNonSchoolDay': true,
    });
    expect(event.occursOn(DateTime(2026, 11, 11)), isTrue);
    expect(event.occursOn(DateTime(2026, 11, 10)), isFalse);
  });
}
