import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'attendance_writer.dart';

class SessionAttendanceController extends ReadController<String> {
  SessionAttendanceController(this.shell, this.group, this.id, this.lesson)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final String group, id;
  final Json? lesson;
  String? _grade;
  late final writer = AttendanceWriter(
    work,
    gradeOf: (key) => key == group ? _grade : null,
  );
  bool get active =>
      current &&
      shell.route.classId == group &&
      shell.route.id == id &&
      !shell.route.denied &&
      shell.router.address.path.endsWith('/attendance');
  @override
  Future<String> read(LevitTaskContext task) async {
    if (!active) {
      throw ApiError(403, null);
    }
    final row = lesson ?? await work.client.lessonSessions.get(id);
    if (row['id'] != id ||
        row['schoolId'] != null && row['schoolId'] != work.schoolId ||
        (row['classGroupId'] ?? row['classId']) != group) {
      throw ApiError(403, null);
    }
    if (row['kind'] != null && row['kind'] != 'lesson') {
      throw ApiError(404, null);
    }
    final cls =
        scope
            ?.findOrNull<ShellDataController>()
            ?.classes
            .where((r) => r['id'] == group)
            .firstOrNull ??
        await work.client.classGroups.get(group);
    if (cls['schoolId'] != work.schoolId ||
        cls['academicYearId'] != work.yearId ||
        cls['id'] != group) {
      throw ApiError(403, null);
    }
    task.throwIfCancelled();
    _grade = cls['gradeLevelId'];
    if (!writer.readable(group)) throw ApiError(403, null);
    return cls['attendanceMode'] as String;
  }

  void daily() {
    if (!active || data != 'daily') return;
    shell.router.open(Uri(pathSegments: ['', 'classes', group, 'attendance']));
  }
}
