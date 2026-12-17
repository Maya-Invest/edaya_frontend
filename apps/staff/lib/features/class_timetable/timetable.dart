import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:timezone/timezone.dart' as tz;

const weekdayKeys = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];
DateTime firstOfWeek(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day - (day.weekday - 1));
String clock(DateTime instant) =>
    instant.toUtc().toIso8601String().substring(11, 16);
String dateKey(String? date) => (date ?? '').split('T').first;
DateTime? timetableDay(String? date) => SchoolDates.parse(dateKey(date));
List<Json> records(Json source, String key) => rows(source[key] ?? []);
String? occurrenceKey(Json event) => event['kind'] == 'lesson'
    ? event['lessonSessionId'] ?? event['id']
    : event['assessmentId'] ?? event['id'];

class TimetableEvent {
  TimetableEvent(
    this.id,
    this.kind,
    this.title,
    this.subject,
    this.teacher,
    this.room,
    this.start,
    this.end,
    this.offering,
    this.status,
    this.lesson,
  );
  final String id, kind, title, subject, teacher, room, status;
  final String? offering;
  final DateTime start, end;
  final Json? lesson;
  bool get isLesson => kind == 'lesson';
  bool get cancelled => status == 'cancelled';
  bool get homework => kind == 'homework';
  bool get pending =>
      isLesson &&
      !cancelled &&
      (status.isEmpty || status == 'pending' || status == 'scheduled');
  String get date => SchoolDates.iso(start);
  String get times =>
      homework ? clock(start) : '${clock(start)} – ${clock(end)}';
  bool overlaps(DateTime a, DateTime b) =>
      !cancelled && !homework && start.isBefore(b) && end.isAfter(a);
  bool matches(String term, String language) => [
    title,
    subject,
    teacher,
    room,
    catalogLabel(subject, language),
    catalogLabel(title, language),
  ].join(' ').toLowerCase().contains(term.trim().toLowerCase());
}

/// A civil-day slice keeps the original occurrence for inspection and edits.
typedef TimetableSlice = ({
  TimetableEvent event,
  DateTime day,
  int start,
  int? end,
});

class Timetable {
  Timetable(this.group, this.raw) {
    final subjects = {
      for (final s in records(raw, 'subjectsRaw'))
        if ((s['schoolId'] == null || s['schoolId'] == group.work.schoolId) &&
            (s['academicYearId'] == null ||
                s['academicYearId'] == group.work.yearId))
          s['id']: s['name'],
    };
    for (final s in records(raw, 'classSubjectsRaw')) {
      if (s['classGroupId'] != group.id || subjects[s['subjectId']] == null) {
        continue;
      }
      labels[s['id']] = subjects[s['subjectId']];
      subjectIds[s['id']] = s['subjectId'];
      if (s['isOffered'] != false) {
        offerings[s['id']] = subjects[s['subjectId']];
      }
    }
    final lessons = {
      for (final r in records(raw, 'lessonSessionsRaw'))
        if (r['classGroupId'] == group.id) r['id']: r,
    };
    final spaces = {
      for (final r in records(raw, 'resourcesRaw'))
        if (r['kind'] == 'location') r['id']: r['name'],
    };
    final people = {
      for (final row in [
        ...records(raw, 'teachersRaw'),
        ...records(raw, 'staffMembersRaw'),
      ])
        row['id']: name(row),
    };
    for (final e in records(raw, 'timetableEventsRaw')) {
      if (e['classGroupId'] != group.id ||
          !const {'lesson', 'assessment'}.contains(e['kind'])) {
        continue;
      }
      final id = occurrenceKey(e);
      if (id == null || id.isEmpty) continue;
      final lesson = e['kind'] == 'lesson' ? lessons[id] : null;
      final String? offering = e['classSubjectId'] ?? lesson?['classSubjectId'];
      if (!group.allows('TIMETABLE_READ', subject: subjectIds[offering])) {
        continue;
      }
      final start = DateTime.parse(e['startsAt']).toUtc(),
          end = DateTime.parse(e['endsAt']).toUtc();
      final match = e['kind'] == 'lesson' ? 'lessonSessionId' : 'assessmentId';
      final room = records(raw, 'resourceAssignmentsRaw')
          .where((r) => r[match] == id)
          .map((r) => spaces[r['resourceId']])
          .whereType<String>()
          .firstOrNull;
      final teachers = <String>{
        for (final t in (e['timetableTeacherIds'] ?? []) as List)
          if (people[t] != null) people[t]!,
        for (final r in [
          ...records(raw, 'teacherAssignmentsRaw'),
          ...records(raw, 'staffAssignmentsRaw'),
        ])
          if ((r[match] == id ||
                  offering != null && r['classSubjectId'] == offering) &&
              (r['status'] == null || r['status'] == 'active') &&
              (r['startsAt'] == null ||
                  !DateTime.parse(r['startsAt']).isAfter(start)) &&
              (r['endsAt'] == null ||
                  DateTime.parse(r['endsAt']).isAfter(start)) &&
              people[r['teacherId'] ?? r['staffId']] != null)
            people[r['teacherId'] ?? r['staffId']]!,
      };
      events.add(
        TimetableEvent(
          id,
          e['kind'],
          e['title'],
          labels[offering] ?? e['subjectLabel'] ?? '',
          e['teacherName'] ?? teachers.join(', '),
          room ?? '',
          start,
          end,
          offering,
          e['status'] ?? lesson?['status'] ?? '',
          lesson,
        ),
      );
    }
    for (final h in records(raw, 'homeworkAssessmentsRaw')) {
      if (h['classGroupId'] != group.id ||
          h['dueAt'] == null ||
          !group.allows(
            'TIMETABLE_READ',
            subject: subjectIds[h['classSubjectId']],
          )) {
        continue;
      }
      final due = DateTime.parse(h['dueAt']).toUtc();
      events.add(
        TimetableEvent(
          'hw-due-${h['id']}',
          'homework',
          h['title'],
          labels[h['classSubjectId']] ?? '',
          '',
          '',
          due,
          due,
          h['classSubjectId'],
          '',
          null,
        ),
      );
    }
    events.sort((a, b) => a.start.compareTo(b.start));
  }
  final ClassContext group;
  final Json raw;
  final labels = <String, String>{},
      offerings = <String, String>{},
      subjectIds = <String, String>{};
  final events = <TimetableEvent>[];
  late final zone = schoolLocation(
    group.work.catalog['school']?['timeZone'] ??
        group.work.catalog['school']?['timezone'],
  );

  // Use the same UTC-backed civil dates as the week URL. The original
  // instants stay on the event and are never reconstructed from a grid cell.
  DateTime civil(DateTime instant) {
    final local = tz.TZDateTime.from(instant, zone);
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    );
  }

  List<TimetableSlice> week(DateTime monday, String query, String language) {
    final until = monday.add(const Duration(days: 7));
    final from = tz.TZDateTime(zone, monday.year, monday.month, monday.day);
    final to = tz.TZDateTime(zone, until.year, until.month, until.day);
    final result = <TimetableSlice>[];
    for (final event in events) {
      if (!event.start.isBefore(to)) break;
      if (event.start.isBefore(from) && !event.end.isAfter(from)) continue;
      if (!event.matches(query, language)) continue;
      final a = civil(event.start), b = civil(event.end);
      final first = DateTime.utc(a.year, a.month, a.day);
      if (!b.isAfter(a)) {
        result.add((
          event: event,
          day: first,
          start: a.hour * 60 + a.minute,
          end: null,
        ));
        continue;
      }
      for (
        var day = first.isBefore(monday) ? monday : first;
        day.isBefore(until) && day.isBefore(b);
        day = day.add(const Duration(days: 1))
      ) {
        result.add((
          event: event,
          day: day,
          start: day == first ? a.hour * 60 + a.minute : 0,
          end: b.difference(day).inMinutes.clamp(1, 1440),
        ));
      }
    }
    return result;
  }

  List<Json> calendar(String date) => records(raw, 'calendarEventsRaw')
      .where(
        (e) =>
            e['academicYearId'] == group.work.yearId &&
            dateKey(e['startDate']).compareTo(date) <= 0 &&
            dateKey(e['endDate']).compareTo(date) >= 0 &&
            switch (e['scopeKind']) {
              'school' => true,
              'grade_level' => e['scopeId'] == group.grade,
              'class_group' => e['scopeId'] == group.id,
              _ => false,
            },
      )
      .toList();
  bool unavailable(String offering, DateTime start, DateTime end) {
    final ids = records(raw, 'teacherAssignmentsRaw')
        .where(
          (r) =>
              r['classSubjectId'] == offering &&
              (r['status'] == null || r['status'] == 'active') &&
              (r['startsAt'] == null ||
                  !DateTime.parse(r['startsAt']).isAfter(start)) &&
              (r['endsAt'] == null ||
                  DateTime.parse(r['endsAt']).isAfter(start)),
        )
        .map((r) => r['teacherId'])
        .toSet();
    final date = SchoolDates.iso(start);
    return records(raw, 'unavailable').any((r) {
      if (!ids.contains(r['teacherId']) ||
          r['academicYearId'] != group.work.yearId ||
          r['isActive'] == false) {
        return false;
      }
      if (r['recurrence'] == 'one_off') {
        return DateTime.parse(r['startsAt']).isBefore(end) &&
            DateTime.parse(r['endsAt']).isAfter(start);
      }
      return r['dayOfWeek'] == weekdayKeys[start.weekday - 1] &&
          (r['effectiveFrom'] == null ||
              dateKey(r['effectiveFrom']).compareTo(date) <= 0) &&
          (r['effectiveUntil'] == null ||
              dateKey(r['effectiveUntil']).compareTo(date) >= 0) &&
          clock(start).compareTo(r['endTime']) < 0 &&
          clock(end).compareTo(r['startTime']) > 0;
    });
  }

  bool closed(String date) =>
      calendar(date).any((e) => e['isNonSchoolDay'] == true);
  TimetableEvent? byId(String? id) =>
      events.where((e) => e.id == id).firstOrNull;
  bool conflict(DateTime a, DateTime b, [String? excluding]) =>
      events.any((e) => e.id != excluding && e.overlaps(a, b));
  bool allows(String permission, [String? key]) =>
      group.allows(permission, subject: subjectIds[key]);
  static Future<Timetable> load(
    Workspace work,
    String id,
    String? period,
  ) async {
    final group = await ClassContext.load(work, id);
    if (!group.allows('TIMETABLE_READ', anySubject: true)) {
      throw ApiError(403, null);
    }
    final today = SchoolDates.parse(schoolToday(work))!;
    final start =
        timetableDay(work.year?['startDate']) ?? DateTime.utc(today.year);
    final end =
        timetableDay(work.year?['endDate']) ?? DateTime.utc(today.year, 12, 31);
    final source = await work.client.getClassTimetableWorkspace({
      'academicYearId': work.yearId,
      'classGroupId': group.id,
      'periodId': ?period,
      'startDate': SchoolDates.iso(start),
      'endDate': SchoolDates.iso(end),
    });
    final teachers = records(
      source,
      'teacherAssignmentsRaw',
    ).map((r) => r['teacherId']).whereType<String>().toSet();
    if (teachers.isNotEmpty &&
        group.allows('TIMETABLE_MANAGE') &&
        work.can('STAFF_READ')) {
      try {
        final rules = await work.client.teacherUnavailabilities.listAll({
          'teacherId': {r'$in': teachers.toList()},
          'academicYearId': work.yearId,
        });
        return Timetable(group, {...source, 'unavailable': rules});
      } on ApiError catch (e) {
        if (e.status != 403) rethrow;
      }
    }
    return Timetable(group, source);
  }
}
