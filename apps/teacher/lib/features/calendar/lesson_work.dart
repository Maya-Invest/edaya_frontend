import 'package:edaya_api_client/edaya_api_client.dart';

import '../context/teacher_context_controller.dart';
import 'teacher_session.dart';

/// What a teacher owes a lesson: its roll and its logbook. Null when it does
/// not apply, or is not known.
class LessonWork {
  const LessonWork({this.roll, this.logbook});

  final bool? roll, logbook;
  bool get unfinished => roll == false || logbook == false;
}

typedef PastLesson = ({TeacherSession session, LessonWork work});

String apiDay(DateTime day) => day.toUtc().toIso8601String().substring(0, 10);

/// Lessons already over, newest first, in every class at once unless one is
/// named. A class with a daily register has no roll of its own per lesson.
Future<List<PastLesson>> readPastLessons(
  SchoolClient client, {
  required String teacherId,
  required String yearId,
  required DateTime from,
  required DateTime to,
  required Iterable<AssignedClass> classes,
  String? classGroupId,
  String? classSubjectId,
}) async {
  final page = await client.getTeacherSessionHistory({
    'teacherId': teacherId,
    'academicYearId': yearId,
    'startDate': apiDay(from),
    'endDate': apiDay(to),
    'classGroupId': ?classGroupId,
    'classSubjectId': ?classSubjectId,
  });
  return pastLessons(page, classes);
}

List<PastLesson> pastLessons(
  Map<String, dynamic> page,
  Iterable<AssignedClass> classes,
) {
  final byId = {for (final c in classes) c.id: c};
  final lessons = [
    for (final row in (page['entries'] as List).cast<Map>())
      if (row['kind'] != 'daily')
        (
          session: TeacherSession(
            id: row['id'] as String,
            title: row['title'] as String? ?? '',
            kind: row['kind'] as String,
            startsAt: DateTime.parse(row['startsAt'] as String),
            endsAt: DateTime.parse(row['endsAt'] as String),
            classGroupId: row['classGroupId'] as String? ?? '',
            classLabel: byId[row['classGroupId']]?.label ?? '',
            subjectLabel: row['subjectLabel'] as String? ?? '',
            classSubjectId: row['classSubjectId'] as String?,
            status: row['status'] as String?,
          ),
          work: LessonWork(
            roll: byId[row['classGroupId']]?.dailyAttendance ?? false
                ? null
                : row['attendanceComplete'] as bool?,
            logbook: row['logbookComplete'] as bool?,
          ),
        ),
  ];
  return lessons
    ..sort((a, b) => b.session.startsAt.compareTo(a.session.startsAt));
}
