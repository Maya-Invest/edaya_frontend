import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/features/students/subject_selection_controller.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'class_teaching_controller.dart';
import 'teaching_subject.dart';

typedef SubjectRoster = ({bool unavailable, List<Json> students});

DateTime rosterMidnight(DateTime day, String? zone) {
  return tz.TZDateTime(
    schoolLocation(zone),
    day.year,
    day.month,
    day.day,
  ).toUtc();
}

class TeachingRosterController extends ReadController<SubjectRoster>
    implements ClassSubjectSelection {
  TeachingRosterController(this.page, this.item, this.at, this.picking)
    : super(page.session, page.work);
  final ClassTeachingController page;
  final TeachingSubject item;
  final String? at;
  final bool picking;
  final _ids = LxVar(<String>{}, isSensitive: true);
  final _editing = LxVar(false);
  @override
  AppShellController get shell => page.shell;
  @override
  String get className => page.data!.group.name;
  @override
  String get classId => page.classId;
  @override
  String get subjectId => item.id;
  bool get canManage =>
      item.optional &&
      item.offered &&
      page.data?.group.allows('ENROLLMENT_MANAGE') == true;
  @override
  bool get canLoad =>
      current &&
      page.canLoad &&
      page.selected == item &&
      page.tab == 'students' &&
      (!picking || canManage);
  @override
  bool get editing =>
      canLoad && picking && _editing.value && page.modal == 'subject-roster';
  @override
  List<Json> get selectedStudents =>
      data!.students.where((row) => checked(row['id'])).toList();
  bool checked(String id) => _ids.value.contains(id);
  bool get anySelected => _ids.value.isNotEmpty;
  bool get allSelected =>
      anySelected && _ids.value.length == data?.students.length;
  late final instant = at == null
      ? DateTime.now().toUtc()
      : DateTime.tryParse(at!)?.toUtc();
  String get day => schoolToday(work, at: instant);
  String label(Json student) =>
      [student['lastName'], student['firstName']].whereType<String>().join(' ');
  void resetDate() {
    if (canLoad && !picking) page.updateQuery({'rosterAt': null});
  }

  void selectDate(DateTime? value) {
    if (value == null || !canLoad || picking) return;
    final school = work.catalog['school'];
    final iso = rosterMidnight(
      value,
      school?['timeZone'] ?? school?['timezone'],
    );
    page.updateQuery({'rosterAt': iso.toIso8601String()});
  }

  void manage() {
    if (canLoad && canManage) page.updateQuery({'modal': 'subject-roster'});
  }

  void choose(String? id) {
    if (!picking || !canLoad || editing || data == null) return;
    final ids = data!.students.map((s) => s['id'] as String).toSet();
    if (id == null) {
      _ids.value = allSelected ? <String>{} : ids;
      return;
    }
    if (!ids.contains(id)) return;
    final next = {..._ids.value};
    if (!next.remove(id)) next.add(id);
    _ids.value = next;
  }

  void proceed() {
    if (picking && canLoad && anySelected) _editing.value = true;
  }

  @override
  void dismiss() {
    if (editing) {
      _editing.value = false;
    } else {
      page.updateQuery({'modal': null});
    }
  }

  @override
  void saved() {
    if (!editing) return;
    page.updateQuery({'modal': null});
    page.refresh();
  }

  Future<List<Json>> _candidates() async {
    final rows = await work.client.enrollments.listAll({
      'classGroupId': classId,
      'academicYearId': work.yearId,
      'status': 'active',
    });
    final now = DateTime.now();
    final matches = <String, String>{
      for (final r in rows)
        if (r['classGroupId'] == classId &&
            r['academicYearId'] == work.yearId &&
            r['status'] == 'active' &&
            (r['endedAt'] == null || DateTime.parse(r['endedAt']).isAfter(now)))
          r['studentId']: r['id'],
    };
    if (matches.isEmpty || !canLoad) return [];
    final people = await work.client.students.listAll({
      'id': {r'$in': matches.keys.toList()},
      'schoolId': work.schoolId,
    });
    return [
      for (final s in people)
        if (matches.containsKey(s['id']) && s['schoolId'] == work.schoolId)
          {...s, 'enrollmentId': matches[s['id']]},
    ];
  }

  @override
  Future<SubjectRoster> read(LevitTaskContext task) async {
    _ids.value = {};
    if (!canLoad) throw ApiError(403, null);
    if (instant == null) throw ApiError(400, null);
    if (picking) {
      final candidates = await _candidates();
      candidates.sort((a, b) => label(a).compareTo(label(b)));
      return (unavailable: false, students: candidates);
    }
    final roster = await work.client.getClassSubjectRoster({
      'classSubjectId': item.id,
      'at': instant!.toIso8601String(),
    }, abortTrigger: task.cancelled);
    if (roster['classSubjectId'] != null &&
        roster['classSubjectId'] != item.id) {
      throw ApiError(403, null);
    }
    final unavailable = roster['basis'] == 'unavailable';
    final students = unavailable ? <Json>[] : rows(roster['students']).toList();
    students.sort((a, b) => label(a).compareTo(label(b)));
    return (unavailable: unavailable, students: students);
  }
}
