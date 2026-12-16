import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';

class StudentAttendanceController extends ReadController<Json> {
  StudentAttendanceController(this.profile)
    : super(profile.session, profile.work);
  final StudentProfileController profile;
  late final writer = AttendanceWriter(
    work,
    gradeOf: (id) => id == group ? (groupData?['gradeLevelId']) : null,
  );
  final _busy = LxVar(false),
      _error = LxVar<String?>(null),
      _status = LxVar('absent');

  late final date = own(TextEditingController(text: schoolToday(work)));
  String get status => _status.value;
  bool get busy => _busy.value;

  String? get error => _error.value;
  bool get active => current && profile.attendance && profile.canReadAttendance;
  String? get group => profile.data?['classId'];
  Json? get groupData => scope
      ?.findOrNull<ShellDataController>()
      ?.classes
      .where(
        (r) =>
            r['id'] == group &&
            r['schoolId'] == work.schoolId &&
            r['academicYearId'] == work.yearId,
      )
      .firstOrNull;
  bool get daily => groupData?['attendanceMode'] == 'daily';
  bool get sessionMode => groupData?['attendanceMode'] == 'session';
  bool get timetable =>
      active &&
      sessionMode &&
      WorkspaceNavigation.enabledLinks.contains(WorkspaceLink.timetable) &&
      writer.allowed('TIMETABLE_READ', group!);
  bool get canRecord =>
      active && daily && writer.allowed('ATTENDANCE_RECORD', group!);
  bool get editing => canRecord && profile.action == 'add-absence';
  List<Json> get items => rows(data?['items'] ?? const []);
  bool get more => data?['nextCursor'] != null;
  @override
  Future<Json> read(LevitTaskContext task) async {
    if (!active) throw ApiError(403, null);
    return work.client.getStudentAttendanceHistory({
      'studentId': profile.id,
    }, abortTrigger: task.cancelled);
  }

  Future<void> loadMore() async {
    if (!active || busy || !more) return;
    final old = data!;
    _busy.value = true;
    _error.value = null;
    try {
      final page = await work.client.getStudentAttendanceHistory({
        'studentId': profile.id,
        'cursor': old['nextCursor'],
      });
      if (!active || old != data) return;
      final seen = items.map((r) => r['id']).toSet();
      publish({
        ...page,
        'items': [
          ...items,
          ...rows(page['items']).where((r) => seen.add(r['id'])),
        ],
      });
    } catch (_) {
      if (active) _error.value = 'load';
    } finally {
      if (current) _busy.value = false;
    }
  }

  void openTimetable() {
    if (timetable) {
      profile.directory.shell.router.openRelated(
        Uri(pathSegments: ['', 'classes', group!, 'timetable']),
      );
    }
  }

  void add() {
    if (!canRecord || busy) return;
    _status.value = 'absent';
    date.text = schoolToday(work);
    _error.value = null;
    profile.open('add-absence');
  }

  void change(String value) {
    if (!busy && editing && {'late', 'absent'}.contains(value)) {
      _status.value = value;
    }
  }

  Future<void> save(String language) async {
    if (!editing || busy) return;
    final day = SchoolDates.input(date.text, language);
    if (SchoolDates.parse(day) == null) {
      _error.value = 'date';
      return;
    }
    _busy.value = true;
    _error.value = null;
    final occurrence = Occurrence.daily(group!, day);
    bool valid() => editing && group == occurrence.group;
    try {
      await writer.save(occurrence, {profile.id: status}, valid);
      if (!valid()) return;

      profile.open(null);
      await refresh();
    } catch (e) {
      if (active) {
        _error.value = e is ApiError && e.status == 403 ? 'denied' : 'save';
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}
