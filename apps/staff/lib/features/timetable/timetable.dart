import '../../core/class_context.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';

/// One lesson, assessment or homework deadline.
class Happening {
  Happening(
    this.id,
    this.kind, {
    required this.title,
    required this.start,
    required this.end,
    this.classId = '',
    this.subject = '',
    this.teacher = '',
    this.room = '',
    this.status = '',
    this.offering,
    this.lesson,
  });

  /// As the server lists it for a class or a teacher.
  factory Happening.event(Json e) => Happening(
    e.opt(e['kind'] == 'lesson' ? 'lessonSessionId' : 'assessmentId') ?? e.id,
    e.s('kind'),
    title: e.s('title'),
    subject: e.s('subjectLabel'),
    teacher: e.s('teacherName'),
    classId: e.s('classGroupId'),
    status: e.s('status'),
    offering: e.opt('classSubjectId'),
    start: e.at('startsAt')!.toUtc(),
    end: e.at('endsAt')!.toUtc(),
  );

  final String id, kind, title, subject, teacher, room, status, classId;
  final String? offering;
  final DateTime start, end;
  final Json? lesson;

  bool get isLesson => kind == 'lesson';
  bool get homework => kind == 'homework';
  bool get cancelled => status == 'cancelled';

  /// Lessons that took place keep their time.
  bool get pending => isLesson && !cancelled && const {'', 'pending', 'scheduled'}.contains(status);
  bool overlaps(DateTime a, DateTime b) =>
      !cancelled && !homework && start.isBefore(b) && end.isAfter(a);
}

/// Where a happening falls in one school day.
typedef DaySlice = ({Happening event, DateTime day, int start, int? end});

List<DaySlice> weekOf(Workspace work, Iterable<Happening> events, DateTime monday) {
  final until = addDays(monday, 7);
  final out = <DaySlice>[];
  for (final event in events) {
    final a = wallClock(work, event.start), b = wallClock(work, event.end);
    final first = DateTime.utc(a.year, a.month, a.day);
    if (!b.isAfter(a)) {
      if (!first.isBefore(monday) && first.isBefore(until)) {
        out.add((event: event, day: first, start: a.hour * 60 + a.minute, end: null));
      }
      continue;
    }
    for (
      var day = first.isBefore(monday) ? monday : first;
      day.isBefore(until) && day.isBefore(b);
      day = addDays(day, 1)
    ) {
      out.add((
        event: event,
        day: day,
        start: day == first ? a.hour * 60 + a.minute : 0,
        end: b.difference(day).inMinutes.clamp(1, 1440),
      ));
    }
  }
  return out;
}

/// The week to show first: this one, or the nearest inside the year.
DateTime openingWeek(Workspace work, String? asked) {
  final today = dayOf(schoolToday(work))!;
  final start = dayOf(work.year?.day('startDate')), end = dayOf(work.year?.day('endDate'));
  return mondayOf(
    dayOf(asked) ??
        (start != null && today.isBefore(start)
            ? start
            : end != null && today.isAfter(end)
            ? end
            : today),
  );
}

/// Everything planned for a class over the year, with what is needed to judge
/// a change: offered subjects, holidays and when its teachers are away.
class Timetable {
  Timetable(this.group, this.raw) {
    final work = group.work;
    final subjects = {
      for (final s in raw.list('subjectsRaw'))
        if ((s['schoolId'] == null || s['schoolId'] == work.schoolId) &&
            (s['academicYearId'] == null || s['academicYearId'] == work.yearId))
          s.id: s.s('name'),
    };
    for (final s in raw.list('classSubjectsRaw')) {
      final name = subjects[s['subjectId']];
      if (s['classGroupId'] != group.id || name == null) continue;
      labels[s.id] = name;
      subjectIds[s.id] = s.s('subjectId');
      if (s['isOffered'] != false) offerings[s.id] = name;
    }
    final lessons = {
      for (final r in raw.list('lessonSessionsRaw'))
        if (r['classGroupId'] == group.id) r.id: r,
    };
    final rooms = {
      for (final r in raw.list('resourcesRaw'))
        if (r['kind'] == 'location') r.id: r.s('name'),
    };
    final people = {
      for (final row in [...raw.list('teachersRaw'), ...raw.list('staffMembersRaw')])
        row.id: personName(row),
    };
    final assigned = [...raw.list('teacherAssignmentsRaw'), ...raw.list('staffAssignmentsRaw')];
    for (final e in raw.list('timetableEventsRaw')) {
      if (e['classGroupId'] != group.id || !const {'lesson', 'assessment'}.contains(e['kind'])) {
        continue;
      }
      final base = Happening.event(e);
      if (base.id.isEmpty) continue;
      final lesson = base.isLesson ? lessons[base.id] : null;
      final offering = base.offering ?? lesson?.opt('classSubjectId');
      if (!group.allows('TIMETABLE_READ', subject: subjectIds[offering])) continue;
      final match = base.isLesson ? 'lessonSessionId' : 'assessmentId';
      final teachers = <String>{
        for (final id in e.strings('timetableTeacherIds')) ?people[id],
        for (final r in assigned)
          if ((r[match] == base.id || offering != null && r['classSubjectId'] == offering) &&
              _during(r, base.start))
            ?people[r['teacherId'] ?? r['staffId']],
      };
      events.add(
        Happening(
          base.id,
          base.kind,
          title: base.title,
          subject: labels[offering] ?? base.subject,
          teacher: base.teacher.isEmpty ? teachers.join(', ') : base.teacher,
          room:
              raw
                  .list('resourceAssignmentsRaw')
                  .where((r) => r[match] == base.id)
                  .map((r) => rooms[r['resourceId']])
                  .whereType<String>()
                  .firstOrNull ??
              '',
          classId: group.id,
          status: base.status.isEmpty ? lesson?.s('status') ?? '' : base.status,
          offering: offering,
          lesson: lesson,
          start: base.start,
          end: base.end,
        ),
      );
    }
    for (final h in raw.list('homeworkAssessmentsRaw')) {
      final due = h.at('dueAt')?.toUtc();
      if (h['classGroupId'] != group.id ||
          due == null ||
          !group.allows('TIMETABLE_READ', subject: subjectIds[h['classSubjectId']])) {
        continue;
      }
      events.add(
        Happening(
          h.id,
          'homework',
          title: h.s('title'),
          subject: labels[h['classSubjectId']] ?? '',
          classId: group.id,
          offering: h.opt('classSubjectId'),
          start: due,
          end: due,
        ),
      );
    }
    events.sort((a, b) => a.start.compareTo(b.start));
  }

  final ClassContext group;
  final Json raw;

  /// Subject names by class offering. [offerings] are the ones still taught.
  final labels = <String, String>{},
      offerings = <String, String>{},
      subjectIds = <String, String>{};
  final events = <Happening>[];

  static bool _during(Json row, DateTime at) =>
      (row['status'] == null || row['status'] == 'active') &&
      !(row.at('startsAt')?.isAfter(at) ?? false) &&
      (row.at('endsAt')?.isAfter(at) ?? true);

  Happening? byId(String? id) => events.where((e) => e.id == id).firstOrNull;
  bool allows(String permission, [String? offering]) =>
      group.allows(permission, subject: subjectIds[offering]);

  /// School holidays and events that concern this class.
  List<Json> calendar(String day) => [
    for (final e in raw.list('calendarEventsRaw'))
      if (e['academicYearId'] == group.work.yearId &&
          e.day('startDate').compareTo(day) <= 0 &&
          e.day('endDate').compareTo(day) >= 0 &&
          switch (e['scopeKind']) {
            'school' || null => true,
            'grade_level' => e['scopeId'] == group.grade,
            'class_group' => e['scopeId'] == group.id,
            _ => false,
          })
        e,
  ];
  bool closed(String day) => calendar(day).any((e) => e.on('isNonSchoolDay'));

  List<Happening> clashes(DateTime a, DateTime b, [String? except]) =>
      events.where((e) => e.id != except && e.overlaps(a, b)).toList();

  Set<String> _teachers(String? offering, DateTime at) => {
    for (final r in raw.list('teacherAssignmentsRaw'))
      if (r['classSubjectId'] == offering && _during(r, at)) ?r.opt('teacherId'),
  };

  final _elsewhere = <String, Future<List<Happening>>>{};

  /// What the teachers of a subject already teach in other classes at these
  /// times. Empty when the person may not read a teacher's timetable.
  Future<List<Happening>> taughtElsewhere(
    String? offering,
    List<(DateTime, DateTime)> spans,
    String? except,
  ) async {
    final work = group.work;
    final first = dayOf(work.year?.day('startDate')), last = dayOf(work.year?.day('endDate'));
    if (first == null || last == null) return const [];
    Future<List<Happening>> read(String teacher) async {
      try {
        final data = await work.client.getTeacherTimetable({
          'teacherId': teacher,
          'startDate': dayKey(addDays(first, -1)),
          'endDate': dayKey(addDays(last, 1)),
        });
        return [
          for (final e in data.list('events'))
            if (e['kind'] == 'lesson' &&
                e['classGroupId'] != group.id &&
                e.at('startsAt') != null &&
                e.at('endsAt') != null)
              Happening.event(e),
        ];
      } on ApiError catch (error) {
        if (error.status != 403) {
          _elsewhere.remove(teacher);
          rethrow;
        }
        return const [];
      }
    }

    final found = <String, Happening>{};
    for (final (start, end) in spans) {
      for (final teacher in _teachers(offering, start)) {
        for (final e in await _elsewhere.putIfAbsent(teacher, () => read(teacher))) {
          if (e.id != except && e.overlaps(start, end)) found[e.id] = e;
        }
      }
    }
    return [...found.values]..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Whether every hour of the lesson's teacher is taken by an absence.
  bool teacherAway(String? offering, DateTime start, DateTime end) {
    final teachers = _teachers(offering, start);
    return raw
        .list('unavailable')
        .any((r) => teachers.contains(r['teacherId']) && ruleCovers(r, start, end));
  }

  static Future<Timetable> load(Workspace work, String id, {String? period}) async {
    final group = await ClassContext.load(work, id);
    if (!group.allows('TIMETABLE_READ', anySubject: true)) throw ApiError(403, null);
    final today = dayOf(schoolToday(work))!;
    final source = await work.client.getClassTimetableWorkspace({
      'academicYearId': work.yearId,
      'classGroupId': group.id,
      'periodId': ?period,
      'startDate': work.year?.opt('startDate')?.split('T').first ?? '${today.year}-01-01',
      'endDate': work.year?.opt('endDate')?.split('T').first ?? '${today.year}-12-31',
    });
    final teachers = {for (final r in source.list('teacherAssignmentsRaw')) ?r.opt('teacherId')};
    var away = const <Json>[];
    if (teachers.isNotEmpty &&
        group.allows('TIMETABLE_MANAGE', anySubject: true) &&
        work.can('STAFF_READ')) {
      try {
        away = await work.client.teacherUnavailabilities.listAll({
          'teacherId': {r'$in': teachers.toList()},
          'academicYearId': work.yearId,
        });
      } on ApiError catch (error) {
        if (error.status != 403) rethrow;
      }
    }
    return Timetable(group, {...source, 'unavailable': away});
  }
}

/// Whether an unavailability rule covers any part of a time span. Both are on
/// the server's clock.
bool ruleCovers(Json rule, DateTime start, DateTime end) {
  if (rule['isActive'] == false) return false;
  if (rule['recurrence'] == 'one_off') {
    final from = rule.at('startsAt'), until = rule.at('endsAt');
    return from != null && until != null && from.isBefore(end) && until.isAfter(start);
  }
  final day = dayKey(start.toUtc());
  String clock(DateTime at) => at.toUtc().toIso8601String().substring(11, 16);
  return rule['dayOfWeek'] == weekdayKeys[start.toUtc().weekday - 1] &&
      (rule.opt('effectiveFrom') == null || rule.day('effectiveFrom').compareTo(day) <= 0) &&
      (rule.opt('effectiveUntil') == null || rule.day('effectiveUntil').compareTo(day) >= 0) &&
      clock(start).compareTo(rule.s('endTime')) < 0 &&
      clock(end).compareTo(rule.s('startTime')) > 0;
}
