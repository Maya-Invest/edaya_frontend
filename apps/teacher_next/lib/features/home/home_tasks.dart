import '../calendar/lesson_work.dart';
import '../context/teacher_context_controller.dart';
import 'home_registers_controller.dart';

enum HomeTaskKind { register, roll, logbook, marks, reports }

/// Something left to finish, already grouped the way a teacher would say it.
class HomeTask {
  const HomeTask({
    required this.kind,
    required this.route,
    required this.classes,
    this.count = 1,
    this.assignmentId,
    this.lesson,
    this.title,
  });

  final HomeTaskKind kind;
  final String route;
  final int count;

  /// Labels of the classes concerned, without repetition.
  final List<String> classes;

  /// Set when the task belongs to one class only.
  final String? assignmentId;
  final PastLesson? lesson;

  /// The assessment to mark.
  final String? title;
}

typedef DraftMarks = ({String id, String title, String classSubjectId});
typedef PendingReports = ({String classId, String periodId, int count});

/// Beyond this many of a kind, one line stands for all of them.
const _separate = 2;

List<HomeTask> homeTasks({
  required List<PastLesson> past,
  required List<HomeRegister> registers,
  required List<DraftMarks> marks,
  required List<PendingReports> reports,
  required List<TeacherAssignmentOption> assignments,
}) {
  TeacherAssignmentOption? forLesson(PastLesson lesson) =>
      assignments
          .where((a) => a.classSubjectId == lesson.session.classSubjectId)
          .firstOrNull ??
      assignments
          .where((a) => a.classGroupId == lesson.session.classGroupId)
          .firstOrNull;
  List<HomeTask> lessons(HomeTaskKind kind, bool Function(LessonWork) missing) {
    final rows = past.where((l) => missing(l.work)).toList();
    final tab = kind == HomeTaskKind.logbook ? '?tab=logbook' : '';
    if (rows.length <= _separate) {
      return [
        for (final row in rows)
          HomeTask(
            kind: kind,
            route: '/session/${Uri.encodeComponent(row.session.id)}$tab',
            classes: [row.session.classLabel],
            assignmentId: forLesson(row)?.id,
            lesson: row,
          ),
      ];
    }
    return [
      HomeTask(
        kind: kind,
        route: '/calendar?tab=history&show=todo',
        count: rows.length,
        classes: {for (final row in rows) row.session.classLabel}.toList()
          ..sort(),
      ),
    ];
  }

  final byOffering = <String, List<DraftMarks>>{};
  for (final sheet in marks) {
    (byOffering[sheet.classSubjectId] ??= []).add(sheet);
  }
  return [
    for (final register in registers)
      if (!register.done)
        HomeTask(
          kind: HomeTaskKind.register,
          route: '/classes/${Uri.encodeComponent(register.id)}/attendance',
          classes: [register.label],
          assignmentId: assignments
              .where((a) => a.classGroupId == register.id)
              .firstOrNull
              ?.id,
        ),
    ...lessons(HomeTaskKind.roll, (work) => work.roll == false),
    ...lessons(HomeTaskKind.logbook, (work) => work.logbook == false),
    for (final MapEntry(key: offering, value: sheets) in byOffering.entries)
      if (assignments.where((a) => a.classSubjectId == offering).firstOrNull
          case final assignment?)
        if (sheets.length <= _separate)
          for (final sheet in sheets)
            HomeTask(
              kind: HomeTaskKind.marks,
              route: Uri(
                path: '/evaluations',
                queryParameters: {'assessment': sheet.id},
              ).toString(),
              classes: [assignment.classLabel],
              assignmentId: assignment.id,
              title: sheet.title,
            )
        else
          HomeTask(
            kind: HomeTaskKind.marks,
            route: '/evaluations',
            count: sheets.length,
            classes: [assignment.classLabel],
            assignmentId: assignment.id,
          ),
    for (final report in reports)
      if (report.count > 0)
        if (assignments
                .where((a) => a.classGroupId == report.classId && a.isHomeroom)
                .firstOrNull
            case final assignment?)
          HomeTask(
            kind: HomeTaskKind.reports,
            route:
                '/report-cards?period=${Uri.encodeComponent(report.periodId)}',
            count: report.count,
            classes: [assignment.classLabel],
            assignmentId: assignment.id,
          ),
  ];
}
