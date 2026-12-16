import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import '../teacher_assignments_controller.dart';
import '../teacher_form.dart';

const hubPath = '/configuration/tools/teacher-assignments';

class TeacherAssignmentHubController extends AssignmentsList
    with LevitTimeMixin
    implements TeacherFormHost {
  TeacherAssignmentHubController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  @override
  StaffRouter get formRouter => shell.router;
  @override
  TeacherFormHost get formHost => this;
  Uri get _uri => formRouter.address;
  @override
  bool get canLoad =>
      current &&
      _uri.path == hubPath &&
      work.yearId != null &&
      WorkspaceLink.tools.allows(work.can) &&
      work.can('STAFF_READ');
  @override
  bool get manage =>
      canLoad &&
      ['STAFF_MANAGE', 'ACCESS_CONTROL_MANAGE'].every(
        (key) => work.scopes(key).whereType<SchoolGrantScope>().isNotEmpty,
      );
  @override
  bool get permitted => manage && editor;
  @override
  String? get teacherId => null;
  @override
  Json? teacher(String id) => data?.teachers[id];
  @override
  Map<String, String> get teacherLabels => {
    for (final entry
        in (data?.teachers.entries ?? <MapEntry<String, Json>>[]).toList()
          ..sort((a, b) => name(a.value).compareTo(name(b.value))))
      entry.key: name(entry.value),
  };
  String? get _mode => _uri.queryParameters['modal'];
  String? get _target => _uri.queryParameters['modalTarget'];
  @override
  Json? get targeted => removing
      ? data?.groups.values
            .expand((rows) => rows)
            .where(
              (row) =>
                  row['id'] == _target && teacher(row['teacherId']) != null,
            )
            .firstOrNull
      : null;
  @override
  bool get removing => _mode == 'delete-assignment';
  @override
  bool get editor => manage && (_mode == 'create' || targeted != null);
  int get activeFilterCount =>
      ['class', 'teacher'].where((key) => filter(key).isNotEmpty).length;
  String filter(String key) => _uri.queryParameters[key]?.trim() ?? '';
  late final search = own(TextEditingController(text: filter('q')));
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => filter('q'), isSensitive: true),
      (value) {
        if (search.text.trim() != value) search.text = value;
      },
    );
  }

  Map<String, List<Json>> get results {
    final q = filter('q').toLowerCase(),
        groupId = filter('class'),
        person = filter('teacher');
    final byTeacher = <String, List<Json>>{};
    final labels = teacherLabels;
    for (final entry in data!.groups.entries) {
      if (groupId.isNotEmpty && groupId != 'all' && groupId != entry.key) {
        continue;
      }
      for (final row in entry.value) {
        final id = row['teacherId'];
        if (!labels.containsKey(id) ||
            person.isNotEmpty && person != 'all' && person != id) {
          continue;
        }
        final words = [
          labels[id],
          data!.classes[entry.key],
          subject(row),
          row['responsibility'],
        ].whereType<String>().join(' ').toLowerCase();
        if (words.contains(q)) byTeacher.putIfAbsent(id, () => []).add(row);
      }
    }
    return {
      for (final id in labels.keys)
        if (byTeacher.containsKey(id)) id: byTeacher[id]!,
    };
  }

  Uri _address({String? modal, String? target, String? key, String? value}) {
    final fields = {
      'q': search.text.trim(),
      'teacher': filter('teacher'),
      'class': filter('class'),
      'modal': ?modal,
      'modalTarget': ?target,
    };
    if (key != null) fields[key] = value ?? '';
    fields.removeWhere((k, v) => v.isEmpty || k != 'q' && v == 'all');
    return Uri(path: hubPath, queryParameters: fields.isEmpty ? null : fields);
  }

  void type(String text) =>
      debounce('hub', const Duration(milliseconds: 250), () => apply());
  void resetFilters() {
    if (!canLoad || editor) return;
    cancelTimer('hub');
    formRouter.replaceQuery(
      Uri(
        path: hubPath,
        queryParameters: search.text.trim().isEmpty
            ? null
            : {'q': search.text.trim()},
      ),
    );
  }

  void apply([String? key, String? value]) {
    if (!canLoad || editor) return;
    cancelTimer('hub');
    formRouter.replaceQuery(_address(key: key, value: value));
  }

  void open([Json? row]) {
    if (!manage ||
        editor ||
        row != null && data?.groups[group(row)]?.contains(row) != true) {
      return;
    }
    cancelTimer('hub');
    formRouter.open(
      _address(
        modal: row == null ? 'create' : 'delete-assignment',
        target: row?['id'],
      ),
    );
  }

  void profile(String id) {
    if (canLoad && teacher(id) != null) {
      formRouter.openRelated(
        Uri(pathSegments: ['', 'school', 'teachers', id, 'profile']),
      );
    }
  }

  void tools() {
    if (canLoad) formRouter.open(Uri(path: '/configuration/tools'));
  }

  @override
  void dismiss() {
    if (canLoad) formRouter.replaceQuery(_address());
  }

  @override
  void saved() {
    if (!canLoad) return;
    dismiss();
    unawaited(refresh());
  }
}
