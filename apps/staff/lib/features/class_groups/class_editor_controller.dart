import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';

import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'class_groups_controller.dart';

import 'class_profile_controller.dart';

enum ClassIssue { invalid, denied, failed }

class ClassEditorController extends ReadController<Map<String, String>> {
  ClassEditorController(this.list, this.discard, this.group)
    : super(list.page.session, list.page.work);
  final ClassGroupsController list;
  final ClassGroup? group;
  bool get editing => group != null;
  bool get manageTeacher => editing && list.page.school('STAFF_MANAGE');
  final _teacher = LxVar<String?>(null, isSensitive: true);
  final _partial = LxVar(false);
  final _removed = <String>{};
  late final _assignmentId = newUuid();
  Teachers? _teachers;
  bool get partial => _partial.value;
  bool get teacherAllowed => manageTeacher && _teachers?.allowed == true;
  String? get teacher => _teacher.value;
  Map<String, String> get teacherNames => _teachers?.names ?? const {};
  String? _initialTeacher;
  bool get teacherChanged =>
      teacherAllowed && (teacher != _initialTeacher || _removed.isNotEmpty);
  void setTeacher(String? id) {
    if (!active ||
        saving ||
        !teacherAllowed ||
        id != null && !teacherNames.containsKey(id)) {
      return;
    }
    _teacher.value = id;
  }

  Json get details => {
    'name': value('name'),
    'shortName': value('shortName'),
    'capacity': int.tryParse(value('capacity')),
    'attendanceMode': daily ? 'daily' : 'session',
    'homeroomStaffId': staffId,
  };
  Json? _committed;
  bool get detailsChanged =>
      _committed == null ||
      details.entries.any((e) => _committed![e.key] != e.value);
  final Future<bool> Function(BuildContext) discard;
  late final _id = newUuid();
  final fields = <String, TextEditingController>{};
  final _values = LxVar(<String, String>{}, isSensitive: true);
  final _daily = LxVar(false);
  final _staffId = LxVar<String?>(null, isSensitive: true);
  final _issue = LxVar<ClassIssue?>(null);
  final _saving = LxVar(false);
  bool _done = false;
  late String _suggestion;
  late String _original;
  ClassIssue? get issue => _issue.value;
  bool get daily => _daily.value;
  String? get staffId => _staffId.value;
  bool get saving => _saving.value;
  bool get active =>
      current &&
      list.canCreate &&
      (editing
          ? list.editing && list.selected?.id == group!.id
          : list.creating);
  String value(String key) => _values.value[key]!.trim();
  bool get validCapacity =>
      value('capacity').isEmpty || (int.tryParse(value('capacity')) ?? 0) > 0;
  bool get validShortName =>
      value('shortName').isNotEmpty &&
      value('shortName').characters.length <= 32;
  bool get ready =>
      active &&
      !saving &&
      data != null &&
      value('name').isNotEmpty &&
      validCapacity &&
      validShortName;
  bool get dirty => editing
      ? detailsChanged || teacherChanged
      : _original != value('name') ||
            suggestShortName(_original) != value('shortName') ||
            value('capacity').isNotEmpty ||
            daily ||
            staffId != null;
  @override
  Future<Map<String, String>> read(LevitTaskContext task) async {
    final staff = await classCoordinators(work);
    task.throwIfCancelled();
    if (active && manageTeacher) {
      final people = await homeroomTeachers(work, group!, editing: true);
      task.throwIfCancelled();
      if (active) {
        _teachers = people;
        _initialTeacher = people.assignments.firstOrNull?['teacherId'];
        _teacher.value = _initialTeacher;
      }
    }
    return staff;
  }

  @override
  void onInit() {
    _original =
        group?.name ??
        suggestClassName(list.level.shortName, list.groups.map((c) => c.name));
    _suggestion = group?.shortName ?? suggestShortName(_original);
    _values.value = {
      'name': _original,
      'shortName': _suggestion,
      'capacity': group?.capacity?.toString() ?? '',
    };
    _daily.value = group?.daily ?? false;
    _staffId.value = group?.staffId;
    if (editing) _committed = details;
    for (final entry in _values.value.entries) {
      fields[entry.key] = own(TextEditingController(text: entry.value));
    }
    own(list.page.shell.router.guardExit(_exit));
    super.onInit();
  }

  Future<bool> _exit(Uri next) async {
    if (!active || _done || next == list.uri) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = list
        .page
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await discard(context) && active && !saving;
  }

  void change(String key, String text) {
    if (!active || saving) return;
    if (!editing && key == 'name') {
      final short = fields['shortName']!;
      final next = suggestShortName(text);
      if (short.text.isEmpty || short.text == _suggestion) short.text = next;
      _suggestion = next;
    }
    _values.value = fields.map((key, f) => MapEntry(key, f.text));
    _issue.value = null;
  }

  void attendance(bool? value) {
    if (value != null && active && !saving) _daily.value = value;
  }

  void coordinator(String? id) {
    if (!active || saving || id != null && !data!.containsKey(id)) return;
    _staffId.value = id;
  }

  void close() {
    if (active && !saving) list.closeEditor();
  }

  Future<void> save() async {
    if (!ready) return;
    _saving.value = true;
    _issue.value = null;
    await runJoin<void>('class', (task) async {
      try {
        if (!editing) {
          await work.client.createClassGroup({
            'id': _id,
            'schoolId': work.schoolId,
            'academicYearId': work.yearId,
            'gradeLevelId': list.level.id,
            ...details,
          });
        } else {
          if (detailsChanged) {
            final currentDetails = details;
            await work.client.updateClassGroupConfiguration({
              'classGroupId': group!.id,
              ...currentDetails,
            });
            if (task.isCancelled || !active) return;
            _committed = currentDetails;
            _partial.value = teacherChanged;
          }
          if (teacherChanged) {
            final assignments = _teachers!.assignments;
            for (final row in assignments) {
              if (_removed.contains(row['id']) || row['teacherId'] == teacher) {
                continue;
              }
              if (task.isCancelled || !active || !manageTeacher) return;
              await work.client.removeTeacherAssignment({
                'teacherAssignmentId': row['id'],
              });
              if (task.isCancelled || !active) return;
              _removed.add(row['id']);
              _partial.value = true;
            }
            if (teacher != null &&
                !assignments.any(
                  (r) =>
                      r['teacherId'] == teacher && !_removed.contains(r['id']),
                )) {
              if (task.isCancelled || !active || !manageTeacher) return;
              await work.client.assignTeacher({
                'id': _assignmentId,
                'teacherId': teacher,
                'academicYearId': work.yearId,
                'kind': 'homeroom',
                'classGroupId': group!.id,
                'classSubjectId': null,
                'responsibility': null,
                'startsAt': null,
                'endsAt': null,
                'status': 'active',
              });
            }
          }
        }
        if (task.isCancelled || !active) return;
        _done = true;
        list.closeEditor(saved: true);
      } catch (error) {
        if (task.isCancelled || !active) return;
        _issue.value = switch (error) {
          ApiError(status: 401 || 403) => ClassIssue.denied,
          ApiError(status: 400 || 409 || 422) => ClassIssue.invalid,
          _ => ClassIssue.failed,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
        }
      } finally {
        if (current) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
