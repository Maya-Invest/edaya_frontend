import 'package:levit_flutter/levit_flutter.dart';
import 'dart:async';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'teacher_fields.dart';

class TeachersController extends DirectoryController with DirectoryActions {
  TeachersController(AppShellController shell)
    : super(shell, Destination.teachers);
  bool get manage =>
      current &&
      work
          .scopes('ACCESS_CONTROL_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty &&
      work.scopes('STAFF_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;
  bool get creating =>
      manage && shell.route.uri.queryParameters['modal'] == 'create';
  void create() {
    if (!manage) return;
    cancelTimer('search');
    shell.router.open(query.address(changes: {'modal': 'create'}));
  }

  void rowAction(Json row, String mode) {
    if (!manage ||
        selected != null ||
        row['schoolId'] != work.schoolId ||
        !const {'edit-profile', 'delete'}.contains(mode)) {
      return;
    }
    cancelTimer('search');
    shell.router.open(query.address(id: row['id'], changes: {'modal': mode}));
  }

  bool get canInvite => manage;
  String? unsent;
  @override
  Set<String> get defaultColumns => const {'assignments', 'status'};
  @override
  Map<String, Field> columns(StaffLabels labels) => {
    for (final key in [
      'assignments',
      'status',
      'identifier',
      'firstName',
      'lastName',
      'sourceFullName',
      'phone',
      'email',
      'accountState',
      ...annualKeys,
      'assignmentSummary',
      'availabilitySummary',
    ])
      key: (
        name: labels.teacherField(key),
        role: switch (key) {
          'assignments' => DeskField.number,
          'status' => DeskField.status,
          'identifier' || 'phone' => DeskField.identifier,
          _ => DeskField.detail,
        },
        sort: defaultColumns.contains(key) ? key : null,
        text: (row) => labels.teacherValue(row, key),
      ),
  };

  @override
  void saveColumns(Set<String> keys) {
    final needsData = keys
        .difference(visible)
        .any(
          {...annualKeys, 'assignmentSummary', 'availabilitySummary'}.contains,
        );
    super.saveColumns(keys);
    if (needsData) {
      if (selecting) select(true);
      unawaited(refresh());
    }
  }

  @override
  Future<DirectoryData> fetch(Json input, LevitTaskContext task) async {
    final api = work.client;
    final result = await api.getTeacherDirectory(
      input,
      abortTrigger: task.cancelled,
    );
    task.throwIfCancelled();
    final page = unpack(result, 'teachers');
    final byId = <String, Json>{};
    for (final row in page.records) {
      if (row['schoolId'] != work.schoolId) throw ApiError(403, null);
      final String id = row['id'];
      byId[id] = {...row, 'assignments': result['assignmentCounts']?[id] ?? 0};
    }
    final year = work.yearId;
    if (year != null && byId.isNotEmpty && current) {
      final filter = <String, dynamic>{
        'academicYearId': year,
        'teacherId': {r'$in': byId.keys.toList()},
      };
      bool relevant(Json r) =>
          byId.containsKey(r['teacherId']) &&
          r['academicYearId'] == year &&
          (r['schoolId'] == null || r['schoolId'] == work.schoolId);
      if (visible.any(annualKeys.contains)) {
        final profiles = await api.teacherAcademicYearProfiles.listAll({
          ...filter,
          'schoolId': work.schoolId,
        });
        final disciplines = visible.contains('declaredDisciplines') && current
            ? await api.academicDisciplines.listAll({'schoolId': work.schoolId})
            : const <Json>[];
        final names = {
          for (final d in disciplines)
            if (d['schoolId'] == work.schoolId) d['id']: d['name'],
        };
        for (final profile in profiles.where(relevant)) {
          byId[profile['teacherId']]!.addAll({
            'declaredDisciplines': [
              for (final id in profile['disciplineIds'] ?? []) names[id] ?? id,
            ].join(', '),
            for (final key in [
              'declaredHours',
              'hoursPeriod',
              'hoursPeriodLabel',
            ])
              key: profile[key],
          });
        }
      }
      if (visible.contains('assignmentSummary') && current) {
        final classes = scope?.findOrNull<ShellDataController>()?.classNames;
        final rules = await api.teacherAssignments.listAll(filter);
        for (final r in rules.where(relevant)) {
          ((byId[r['teacherId']]!['assignmentSummary'] ??= <Json>[])
                  as List<Json>)
              .add({...r, 'className': classes?[r['classGroupId']]});
        }
      }
      if (visible.contains('availabilitySummary') && current) {
        final rules = await api.teacherUnavailabilities.listAll(filter);
        for (final r in rules.where(relevant)) {
          ((byId[r['teacherId']]!['availabilitySummary'] ??= <Json>[])
                  as List<Json>)
              .add(r);
        }
      }
    }
    return (records: byId.values.toList(), total: page.total);
  }
}
