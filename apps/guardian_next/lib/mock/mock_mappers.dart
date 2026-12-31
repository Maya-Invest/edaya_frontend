import '../features/calendar/models/calendar_session.dart';
import '../features/calendar/models/logbook_entry.dart';
import '../features/calendar/models/school_event.dart';
import 'mock_store.dart';

String mockSessionKind(HomeDayCategory category) {
  return switch (category) {
    HomeDayCategory.lesson => 'lesson',
    HomeDayCategory.assessment => 'assessment',
  };
}

CalendarSession calendarSessionFromMock(MockSession session) {
  final startsAt = DateTime(
    session.date.year,
    session.date.month,
    session.date.day,
    session.startHour,
  );
  final endsAt = DateTime(
    session.date.year,
    session.date.month,
    session.date.day,
    session.endHour,
  );
  return CalendarSession(
    id: session.id,
    title: session.subject,
    kind: mockSessionKind(session.category),
    startsAt: startsAt,
    endsAt: endsAt,
    subjectLabel: session.subject,
    teacherName: session.teacher,
  );
}

SchoolEvent schoolEventFromMock(MockEvent event) {
  return SchoolEvent(
    title: event.title,
    startDate: event.date,
    endDate: event.endDate ?? event.date,
    kind: event.kind,
    isNonSchoolDay: event.isNonSchoolDay,
    description: event.description,
  );
}

LogbookEntry logbookEntryFromMock(MockLogbookEntry entry) {
  return LogbookEntry(
    chapter: entry.chapter,
    content: entry.content,

    homework: entry.homework,
    objectives: entry.objectives,
  );
}
