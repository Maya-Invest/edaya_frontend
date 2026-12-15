import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'guardian_fields.dart';

class GuardiansController extends DirectoryController with DirectoryActions {
  GuardiansController(AppShellController shell)
    : super(shell, Destination.guardians);
  bool get manage =>
      current &&
      work.scopes('PARENT_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;
  bool get creating =>
      manage && shell.route.uri.queryParameters['modal'] == 'create';
  void create() {
    if (!manage) return;
    cancelTimer('search');
    shell.router.open(query.address(changes: {'modal': 'create'}));
  }

  @override
  Set<String> get defaultColumns => const {'phone', 'students'};
  @override
  Map<String, Field> columns(StaffLabels labels) => {
    for (final key in [
      'phone',
      'students',
      ...identityFields,
      'email',
      'alternativePhone',
      ...notificationFields,
      'hasAccess',
      'accountState',
      'relationshipSummary',
    ])
      key: (
        name: labels.guardianField(key),
        role: key == 'phone' ? DeskField.identifier : DeskField.detail,
        sort: const {'phone', 'students'}.contains(key) ? key : null,
        text: (row) => labels.guardianValue(row, key),
      ),
  };

  @override
  Future<DirectoryData> fetch(Json input, LevitTaskContext task) async {
    final result = await work.client.getGuardianDirectory(
      input,
      abortTrigger: task.cancelled,
    );
    final page = unpack(result, 'guardiansRaw');
    if (page.records.any((r) => r['schoolId'] != work.schoolId)) {
      throw ApiError(403, null);
    }
    final students = {
      for (final student in rows(result['studentsRaw'] ?? []))
        if (student['schoolId'] == work.schoolId) student['id']: student,
    };
    final links = <String, List<Json>>{};
    for (final link in rows(result['linksRaw'] ?? [])) {
      if (link['schoolId'] != work.schoolId) continue;
      (links[link['guardianId']] ??= []).add({
        ...link,
        'student': students[link['studentId']],
      });
    }
    return (
      records: [
        for (final row in page.records)
          {...row, 'links': links[row['id']] ?? <Json>[]},
      ],
      total: page.total,
    );
  }
}
