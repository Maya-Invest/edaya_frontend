import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'class_groups_controller.dart';

Future<Map<String, String>> classCoordinators(
  Workspace work, {
  bool active = true,
}) async {
  try {
    final rows = await work.client.staffMembers.listAll({
      'schoolId': work.schoolId,
      'accountKind': 'human',
    });
    if (rows.any((s) => s['schoolId'] != work.schoolId)) {
      throw const FormatException('Staff scope mismatch');
    }
    rows.sort((a, b) => name(a).compareTo(name(b)));
    return {
      for (final row in rows)
        if (row['accountKind'] == 'human' &&
            (!active || row['isActive'] == true))
          row['id'] as String: name(row),
    };
  } on ApiError catch (error) {
    if (error.status == 403) return {};
    rethrow;
  }
}

typedef Teachers = ({
  Map<String, String> names,
  List<Json> assignments,
  bool allowed,
});

Future<Teachers> homeroomTeachers(
  Workspace work,
  ClassGroup group, {
  bool editing = false,
}) async {
  if (group.yearId != work.yearId) {
    throw const FormatException('Class year mismatch');
  }
  try {
    final rows = await work.client.teacherAssignments.listAll({
      'classGroupId': group.id,
      'academicYearId': group.yearId,
      'kind': 'homeroom',
      'status': 'active',
    });
    if (rows.any(
      (r) =>
          r['schoolId'] != null && r['schoolId'] != work.schoolId ||
          r['classGroupId'] != group.id ||
          r['academicYearId'] != group.yearId,
    )) {
      throw const FormatException('Teacher assignment scope mismatch');
    }
    final active = rows
        .where((r) => r['kind'] == 'homeroom' && r['status'] == 'active')
        .toList();
    final ids = active.map((r) => r['teacherId'] as String).toSet();
    final teachers = editing || ids.isNotEmpty
        ? await work.client.teachers.listAll({
            'schoolId': work.schoolId,
            if (!editing) 'id': {r'$in': ids.toList()},
          })
        : <Json>[];
    if (teachers.any((r) => r['schoolId'] != work.schoolId)) {
      throw const FormatException('Teacher scope mismatch');
    }
    teachers.sort((a, b) => name(a).compareTo(name(b)));
    return (
      names: {
        for (final r in teachers)
          if (r['isActive'] == true) r['id'] as String: name(r),
      },
      assignments: active,
      allowed: true,
    );
  } on ApiError catch (error) {
    if (error.status == 403) {
      return (
        names: const <String, String>{},
        assignments: const <Json>[],
        allowed: false,
      );
    }
    rethrow;
  }
}

typedef ProfilePeople = ({String? staff, String? teacher});

class ClassProfileController extends ReadController<ProfilePeople> {
  ClassProfileController(this.list, this.group)
    : super(list.page.session, list.page.work);
  final ClassGroupsController list;
  final ClassGroup group;

  @override
  bool get canLoad => !list.assignments;
  static bool currentAssignment(Json row, DateTime now) {
    if (row['startsAt'] != null) {
      final start = DateTime.tryParse(row['startsAt']);
      if (start == null || now.isBefore(start)) return false;
    }
    if (row['endsAt'] != null) {
      final end = DateTime.tryParse(row['endsAt']);
      if (end == null || !now.isBefore(end)) return false;
    }
    return true;
  }

  @override
  Future<ProfilePeople> read(LevitTaskContext task) async {
    final staff = await classCoordinators(work, active: false);
    final teachers = await homeroomTeachers(work, group);
    final now = DateTime.now();
    final names =
        teachers.assignments
            .where((r) => currentAssignment(r, now))
            .map((r) => teachers.names[r['teacherId']])
            .whereType<String>()
            .toSet()
            .toList()
          ..sort();
    return (
      staff: staff[group.staffId],
      teacher: names.isEmpty ? null : names.join(', '),
    );
  }
}
