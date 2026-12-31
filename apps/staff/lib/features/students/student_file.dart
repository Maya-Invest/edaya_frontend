import 'package:edaya_workbench/edaya_workbench.dart';

import '../../core/errors.dart';
import '../../core/scope.dart';
import '../shared/people.dart';

/// One student with what this person may do for them.
class StudentFile {
  StudentFile(
    this.work,
    this.student, {
    this.classId,
    this.enrollmentId,
    this.group,
    this.average,
    this.attendance,
  });

  final Workspace work;
  final Json student;
  final String? classId, enrollmentId;

  /// The class this year, when this person may see it.
  final Json? group;
  final num? average, attendance;

  String get id => student.id;
  String get name => personName(student);
  bool can(String permission) => work.forStudent(permission, id, classId);
  String get account => 'sya:${work.schoolId}:$id:${work.yearId}';

  /// The class seen from its own list keeps that list's term.
  static Future<StudentFile> load(
    Workspace work,
    String id,
    Lang lang, {
    required Future<Json?> Function(String id) classById,
    String? classId,
    String? periodId,
  }) async {
    final data = await work.client.runQuery('get-student-profile', {
      'studentId': id,
      if (classId != null && periodId != null)
        'classScope': {'classGroupId': classId, 'periodId': periodId},
    });
    final profile = data.obj('profile');
    if (profile.isEmpty) {
      throw Refusal(
        lang.t(
          'This student does not exist or is not in your access.',
          'Cet élève n’existe pas ou n’est pas dans votre accès.',
        ),
      );
    }
    Json? group;
    final placed = profile.opt('classId');
    if (placed != null) {
      try {
        group = await classById(placed);
      } catch (_) {
        // The class name is a convenience. The file opens without it.
      }
    }
    return StudentFile(
      work,
      profile.obj('student'),
      classId: placed,
      enrollmentId: profile.opt('enrollmentId'),
      group: group,
      average: studentAverage(profile),
      attendance: profile.n('attendance'),
    );
  }
}
