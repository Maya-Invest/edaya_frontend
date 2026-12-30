import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../live/entity_queries.dart';
import '../calendar/lesson_work.dart';
import '../calendar/teacher_session.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import 'home_registers_controller.dart';
import 'home_tasks.dart';

/// How a class stands: how much of its programme is covered.
typedef ClassProgress = ({int? percent, int chapters, int completed});

/// Everything Home and the class pages say beyond today's timetable, read in
/// every class at once. Each answer fails on its own: a missing one is named,
/// never shown as zero.
class HomeWorkController extends LevitController {
  HomeWorkController({
    required this.client,
    required this.teacher,
    required this.year,
    required this.schoolNow,
  });

  final SchoolClientFactory client;
  final TeacherContextController teacher;
  final AcademicYearController year;
  final tz.TZDateTime Function() schoolNow;

  /// Further back, the calendar's history is the place to look.
  static const days = 14;

  final _past = LxVar<List<PastLesson>>(const [], isSensitive: true);
  late final past = _past.asReadable;
  final _ahead = LxVar<List<TeacherSession>>(const [], isSensitive: true);
  late final ahead = _ahead.asReadable;
  final _rolls = LxVar<Map<String, bool>>(const {}, isSensitive: true);

  /// Whether the roll of a lesson in progress is finished.
  late final rolls = _rolls.asReadable;
  final _registers = LxVar<List<HomeRegister>>(const [], isSensitive: true);
  late final registers = _registers.asReadable;
  final _marks = LxVar<List<DraftMarks>>(const [], isSensitive: true);
  late final marks = _marks.asReadable;
  final _reports = LxVar<List<PendingReports>>(const [], isSensitive: true);
  late final reports = _reports.asReadable;
  final _progress = LxVar<Map<String, ClassProgress>>(
    const {},
    isSensitive: true,
  );

  /// By class subject.
  late final progress = _progress.asReadable;
  final _failed = LxVar<Set<String>>(const {});
  late final failed = _failed.asReadable;
  final _read = LxVar(false);

  /// Whether a first answer has arrived.
  late final read = _read.asReadable;

  List<HomeTask> get tasks => homeTasks(
    past: past.value,
    registers: registers.value,
    marks: marks.value,
    reports: reports.value,
    assignments: teacher.assignments.value,
  );

  /// What is left to finish in one assignment. The pupils' daily register and
  /// the lessons belong to the class, whatever the subject.
  List<HomeTask> tasksOf(TeacherAssignmentOption option) => homeTasks(
    past: [
      for (final lesson in past.value)
        if (option.classSubjectId == null
            ? lesson.session.classGroupId == option.classGroupId
            : lesson.session.classSubjectId == option.classSubjectId)
          lesson,
    ],
    registers: [
      for (final register in registers.value)
        if (option.isHomeroom && register.id == option.classGroupId) register,
    ],
    marks: [
      for (final sheet in marks.value)
        if (sheet.classSubjectId == option.classSubjectId) sheet,
    ],
    reports: [
      for (final report in reports.value)
        if (option.isHomeroom && report.classId == option.classGroupId) report,
    ],
    assignments: [option],
  );

  int _generation = 0;
  Object? _owner;

  void _forget() {
    _past.value = const [];
    _ahead.value = const [];
    _rolls.value = const {};
    _registers.value = const [];
    _marks.value = const [];
    _reports.value = const [];
    _progress.value = const {};
    _failed.value = const {};
    _read.value = false;
  }

  Future<void> load() async {
    final id = teacher.teacherId.value;
    final yearId = year.selectedYearId.value;
    if (isClosed || id == null || yearId == null) return;
    // Another school, year or list of classes: nothing read before applies.
    final owner = (
      id,
      yearId,
      teacher.selection?.schoolId,
      [for (final a in teacher.assignments.value) a.id].join(','),
    );
    if (_owner != owner) Levit.batch(_forget);
    _owner = owner;
    final generation = ++_generation;
    bool current() => !isClosed && generation == _generation;
    final api = client();
    final now = schoolNow();
    final failures = <String>{};
    Future<void> part<T>(
      String name,
      Future<T> Function() read,
      void Function(T) keep,
    ) async {
      try {
        final value = await read();
        if (current()) keep(value);
      } on Object {
        failures.add(name);
      }
    }

    final offerings = teacher.taughtClassSubjectIds.value.toList();
    final classes = teacher.assignedClasses.value;
    await Future.wait([
      part(
        'lessons',
        () => readPastLessons(
          api,
          teacherId: id,
          yearId: yearId,
          from: now.subtract(const Duration(days: days)),
          to: now.add(const Duration(days: 1)),
          classes: classes,
        ),
        (rows) => _past.value = rows,
      ),
      part('timetable', () => _readAhead(api, id, now, generation), (rows) {
        _ahead.value = rows;
      }),
      part(
        'register',
        () => readHomeRegisters(client, [
          for (final c in classes)
            if (c.dailyAttendance &&
                teacher.assignments.value.any(
                  (a) => a.classGroupId == c.id && a.isHomeroom,
                ))
              c,
        ], now),
        (rows) => _registers.value = rows,
      ),
      part(
        'marks',
        () => _readDrafts(api, offerings, now),
        (rows) => _marks.value = rows,
      ),
      part(
        'reports',
        () => _readReports(api, yearId, now),
        (rows) => _reports.value = rows,
      ),
      part(
        'progress',
        () => _readProgress(api, offerings),
        (rows) => _progress.value = rows,
      ),
    ]);
    if (!current()) return;
    _failed.value = failures;
    _read.value = true;
  }

  /// Lessons of the coming week, and the rolls of those in progress.
  Future<List<TeacherSession>> _readAhead(
    SchoolClient api,
    String teacherId,
    tz.TZDateTime now,
    int generation,
  ) async {
    final labels = {
      for (final c in teacher.assignedClasses.value) c.id: c.label,
    };
    final events = await fetchTeacherTimetableOccurrences(
      api,
      teacherId,
      range: PlanningDateRange(
        startDate: apiDay(now.subtract(const Duration(days: 1))),
        endDate: apiDay(now.add(const Duration(days: 8))),
      ),
    );
    final sessions = [
      for (final event in events)
        if (!{'canceled', 'cancelled'}.contains(event.status) &&
            event.endsAt.isAfter(now))
          TeacherSession.fromOccurrence(
            event,
            classLabel: labels[event.classGroupId] ?? event.classGroupId,
          ),
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final daily = {
      for (final c in teacher.assignedClasses.value)
        if (c.dailyAttendance) c.id,
    };
    final rolls = <String, bool>{};
    for (final session in sessions) {
      if (session.startsAt.isAfter(now)) break;
      if (session.kind != 'lesson' || daily.contains(session.classGroupId)) {
        continue;
      }
      try {
        final call = await api.runQuery(AttendanceCallCommands.getCall, {
          'occurrence': lessonAttendanceOccurrence(session.id),
        });
        rolls[session.id] = call['submitted'] == true;
      } on Object {
        continue;
      }
    }
    if (!isClosed && generation == _generation) _rolls.value = rolls;
    return [
      for (final session in sessions)
        if (session.startsAt.isAfter(now)) session,
    ];
  }

  Future<List<DraftMarks>> _readDrafts(
    SchoolClient api,
    List<String> offerings,
    DateTime now,
  ) async {
    if (offerings.isEmpty) return const [];
    final rows = await api.assessments.listAll(
      recordsForField('classSubjectId', offerings),
    );
    final drafts = [
      for (final row in rows)
        if (row['marksStatus'] == 'draft' &&
            parseApiDateTime(row['startsAt'] ?? row['dueAt'])?.isAfter(now) !=
                true)
          row,
    ]..sort((a, b) => '${a['startsAt']}'.compareTo('${b['startsAt']}'));
    return [
      for (final row in drafts)
        (
          id: row['id'] as String,
          title: row['title'] as String? ?? '',
          classSubjectId: row['classSubjectId'] as String,
        ),
    ];
  }

  Future<List<PendingReports>> _readReports(
    SchoolClient api,
    String yearId,
    DateTime now,
  ) async {
    final homerooms = {
      for (final a in teacher.assignments.value)
        if (a.isHomeroom) a.classGroupId,
    };
    if (homerooms.isEmpty) return const [];
    final period = currentAcademicPeriodId(
      sortAcademicPeriods(
        await api.academicPeriods.list(academicPeriodsForYear(yearId)),
      ),
      onDate: now,
    );
    if (period == null) return const [];
    return [
      for (final id in homerooms)
        await () async {
          final page = await api.getClassReportRoster({
            'classGroupId': id,
            'periodId': period,
            'view': 'summary',
          });
          final totals = page['totals'] as Map;
          final left =
              (totals['generatedCount'] as int) -
              (totals['commentFilledCount'] as int);
          return (classId: id, periodId: period, count: left < 0 ? 0 : left);
        }(),
    ];
  }

  Future<Map<String, ClassProgress>> _readProgress(
    SchoolClient api,
    List<String> offerings,
  ) async {
    if (offerings.isEmpty) return const {};
    final rows = await api.classSubjects.list(entitiesByIds(offerings));
    return {
      for (final row in rows)
        row['id'] as String: (
          percent: (row['completedPercentage'] as num?)?.round(),
          chapters: (row['chapterCount'] as num?)?.toInt() ?? 0,
          completed: (row['completedChapterCount'] as num?)?.toInt() ?? 0,
        ),
    };
  }
}
