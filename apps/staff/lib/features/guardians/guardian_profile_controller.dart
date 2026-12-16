import 'package:levit_flutter/levit_flutter.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';

class GuardianProfileController extends ProfileController {
  GuardianProfileController(DirectoryController directory, String id)
    : super(directory, Destination.guardians, id);

  bool get active =>
      current &&
      directory.selected == id &&
      directory.profileKind == kind &&
      work.can('PARENT_READ');
  bool get manage =>
      active &&
      work.scopes('PARENT_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;
  bool get canLink => manage && work.can('STUDENT_READ');
  String get displayName => name(data ?? {});
  String get preferred =>
      data?['phone']?.toString().trim().isNotEmpty == true ? 'phone' : 'email';
  String? className(Json person) {
    final id = person['classId'] as String?;
    if (id == null || !work.can('CLASS_READ')) return null;
    return scope?.findOrNull<ShellDataController>()?.classNames[id] ?? id;
  }

  String? get action =>
      manage ? directory.shell.router.address.queryParameters['modal'] : null;
  String? get target {
    final value = directory.shell.router.address.queryParameters['modalTarget'];
    if (value == null || !value.startsWith('$id:')) return null;
    return value.substring(id.length + 1);
  }

  Json? get targetedLink =>
      links.where((l) => l['studentId'] == target).firstOrNull;
  List<Json> get links => rows(data?['links'] ?? []);
  void openAction(String? mode, {String? student}) {
    if (!active || mode != null && !manage) return;
    final uri = directory.shell.router.address;
    final params = {...uri.queryParameters}
      ..remove('modal')
      ..remove('modalTarget');
    if (mode != null) params['modal'] = mode;
    if (student != null) params['modalTarget'] = '$id:$student';
    final next = Uri(
      path: uri.path,
      queryParameters: params.isEmpty ? null : params,
    );
    final origin = directory.shell.route.from;
    if (mode == null && origin == null) {
      directory.shell.router.replaceQuery(next);
    } else {
      directory.shell.router.open(next, from: origin);
    }
  }

  void dismiss() => openAction(null);
  void close() => directory.closeProfile();
  void openStudent(Json student) {
    if (active &&
        work.forStudent('STUDENT_READ', student['id'], student['classId'])) {
      directory.shell.router.openRelated(
        Uri(path: Destination.students.detail(student['id'])),
      );
    }
  }

  void saved() {
    if (!active) return;
    unawaited(directory.invalidate());
    unawaited(refresh());
    dismiss();
  }

  Future<void> photoSaved(String path) async {
    if (!manage) return;
    await work.client.updateGuardianProfile({
      'guardianId': id,
      'photoUrl': path,
    });
    if (active) saved();
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final response = await work.client.getGuardianProfile({
      'guardianId': id,
    }, abortTrigger: task.cancelled);
    final guardian = response['guardian'] as Json?;
    if (guardian == null) throw ApiError(404, null);
    if (!active ||
        guardian['id'] != id ||
        guardian['schoolId'] != work.schoolId) {
      throw ApiError(403, null);
    }
    final links = rows(response['links'] ?? [])
        .where((r) => r['guardianId'] == id && r['schoolId'] == work.schoolId)
        .toList();
    final ids = links.map((l) => l['studentId']).toSet().toList();
    final students = <String, Json>{};
    if (ids.isNotEmpty && work.can('STUDENT_READ')) {
      for (int i = 0; i < ids.length; i += 50) {
        if (!active) throw ApiError(403, null);
        final values = await work.client.students.listAll({
          'id': {r'$in': ids.skip(i).take(50).toList()},
        });
        if (!active) throw ApiError(403, null);
        final placements = work.can('CLASS_READ')
            ? await work.client.enrollments.listAll({
                'studentId': {r'$in': ids.skip(i).take(50).toList()},
                'academicYearId': ?work.yearId,
                'status': 'active',
              })
            : const <Json>[];
        final classes = {
          for (final placement in placements)
            placement['studentId']: placement['classGroupId'],
        };
        for (final student in values) {
          if (student['schoolId'] == work.schoolId &&
              ids.contains(student['id'])) {
            students[student['id']] = {
              ...student,
              'classId': classes[student['id']],
            };
          }
        }
      }
    }
    return {
      ...guardian,
      'links': <Json>[
        for (final link in links)
          {...link, 'student': students[link['studentId']]},
      ],
    };
  }
}
