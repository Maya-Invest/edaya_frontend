import 'package:levit_flutter/levit_flutter.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'staff_records.dart';

class StaffController extends DirectoryController with DirectoryActions {
  StaffController(AppShellController shell) : super(shell, Destination.staff);
  bool grant(String name) =>
      current && work.scopes(name).whereType<SchoolGrantScope>().isNotEmpty;
  bool get manage => grant('STAFF_MANAGE');
  bool get audit => grant('ACCESS_CONTROL_READ');
  bool get assign =>
      audit && grant('ACCESS_CONTROL_MANAGE') && work.yearId != null;
  String? get action =>
      manage ? shell.router.address.queryParameters['modal'] : null;
  bool get creating => action == 'create';
  bool get permissions =>
      shell.router.address.pathSegments.last == 'permissions';
  void create() {
    if (!manage) return;
    cancelTimer('search');
    shell.router.open(query.address(changes: {'modal': 'create'}));
  }

  void dismiss() => shell.router.replaceQuery(
    query.address(id: selected).replace(path: shell.router.address.path),
  );
  void opened(String id) =>
      shell.router.replace(query.address(id: id).toString());
  void backToProfile() => shell.router.open(query.address(id: selected));
  void rosterChanged() {
    unawaited(refresh());
    unawaited(scope?.findOrNull<ShellDataController>()?.refresh());
  }

  @override
  Set<String> get defaultColumns => const {'role', 'classes'};
  @override
  Map<String, Field> columns(StaffLabels labels) => {
    for (final key in [
      'role',
      'classes',
      'firstName',
      'lastName',
      'identifier',
      'phone',
      'email',
      'account',
      'isActive',
      'responsibilities',
      if (audit) 'permissions',
    ])
      key: (
        name: labels.staffField(key),
        role: switch (key) {
          'isActive' => DeskField.status,
          'identifier' || 'phone' => DeskField.identifier,
          _ => DeskField.detail,
        },
        sort: const {'role', 'classes'}.contains(key) ? key : null,
        text: (row) => labels.staffValue(row, key),
      ),
  };
  @override
  void saveColumns(Set<String> keys) {
    final load =
        !visible.contains('permissions') && keys.contains('permissions');
    super.saveColumns(keys);
    if (load) unawaited(refresh());
  }

  @override
  Future<DirectoryData> fetch(Json input, LevitTaskContext task) async {
    final response = await work.client.getStaffDirectory(
      input,
      abortTrigger: task.cancelled,
    );
    task.throwIfCancelled();
    final page = unpack(response, 'staff');
    final records = StaffRecords(work.schoolId, response);
    final people = page.records.map(records.member).toList();
    if (audit &&
        work.yearId != null &&
        people.isNotEmpty &&
        visible.contains('permissions')) {
      final assignments = await work.client.staffManualPermissionAssignments
          .listAll({
            'staffId': {r'$in': people.map((m) => m['id']).toList()},
            'academicYearId': work.yearId,
          });
      for (final person in people) {
        person['permissions'] = assignments
            .where(
              (a) =>
                  a['staffId'] == person['id'] &&
                  a['schoolId'] == work.schoolId &&
                  a['academicYearId'] == work.yearId,
            )
            .toList();
      }
    }
    return (records: people, total: page.total);
  }
}
