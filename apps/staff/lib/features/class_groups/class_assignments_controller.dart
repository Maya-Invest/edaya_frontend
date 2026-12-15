import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_groups_controller.dart';

typedef ClassAssignmentData = ({
  List<Json> records,
  Map<String, String> staff,
  Set<String> active,
  List<String> permissions,
  Json? target,
});

class ClassAssignmentsController extends ReadController<ClassAssignmentData> {
  ClassAssignmentsController(this.list, this.group)
    : mode = list.page.modal,
      targetId = list.uri.queryParameters['modalTarget'],
      super(list.page.session, list.page.work);
  final ClassGroupsController list;
  final ClassGroup group;
  final String? mode, targetId;
  bool _school(String permission) =>
      work.scopes(permission).whereType<SchoolGrantScope>().isNotEmpty;
  @override
  bool get canLoad =>
      current &&
      list.here &&
      list.assignments &&
      list.selected?.id == group.id &&
      group.yearId == work.yearId &&
      list.page.modal == mode &&
      list.uri.queryParameters['modalTarget'] == targetId;
  bool get manage =>
      canLoad && _school('STAFF_MANAGE') && _school('ACCESS_CONTROL_MANAGE');
  bool canRemove(Json row) =>
      manage &&
      (_school('ACCESS_CONTROL_READ') || row['staffId'] == work.member.actor);
  bool get editing =>
      mode == 'form' && manage && (targetId == null || data?.target != null);
  bool get deleting =>
      mode == 'delete-assignment' &&
      data?.target != null &&
      canRemove(data!.target!);
  bool get refused =>
      const {'delete-assignment', 'form'}.contains(mode) &&
      !editing &&
      !deleting;
  final _busy = LxVar(false), _invalid = LxVar(false), _failed = LxVar(false);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get invalid => _invalid.value;
  final _member = LxVar<String?>(null, isSensitive: true);
  final _permissions = LxVar<Set<String>>({});
  final _search = LxVar('');
  final _staffSearch = LxVar('');
  late final responsibility = own(TextEditingController());
  late final search = own(TextEditingController()),
      memberSearch = own(TextEditingController());
  final _id = newUuid();
  String? get member => _member.value;
  Set<String> get selected => _permissions.value;
  Set<String> _original = {};
  bool _saved = false;
  bool get dirty =>
      editing &&
      data != null &&
      (member != data!.target?['staffId'] ||
          responsibility.text != (data!.target?['responsibility'] ?? '') ||
          _original.length != selected.length ||
          !_original.containsAll(selected));
  Iterable<String> choices(String Function(String) label) => data!.permissions
      .where((p) => '$p ${label(p)}'.toLowerCase().contains(_search.value));
  Map<String, String> get members => {
    for (final e in data!.staff.entries)
      if (data!.active.contains(e.key) &&
          (e.value.toLowerCase().contains(_staffSearch.value) ||
              e.key == member))
        e.key: e.value,
  };
  void filter(String value) => _search.value = value.toLowerCase().trim();
  void filterStaff(String value) =>
      _staffSearch.value = value.toLowerCase().trim();
  void choose(String? key) {
    if (!busy && editing && data!.active.contains(key)) _member.value = key;
  }

  void toggle(String key) {
    if (!busy && editing && data!.permissions.contains(key)) {
      _permissions.value = selected.contains(key)
          ? ({...selected}..remove(key))
          : {...selected, key};
    }
  }

  @override
  void onInit() {
    super.onInit();
    final router = list.page.shell.router;
    own(
      router.guardExit((next) async {
        if (!canLoad || _saved || next == list.uri) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            canLoad &&
            !busy;
      }),
    );
  }

  @override
  Future<ClassAssignmentData> read(LevitTaskContext task) async {
    final api = work.client;
    final (records, members) = await (
      api.staffAssignments.listAll({
        'classGroupId': group.id,
        'academicYearId': work.yearId,
      }),
      api.staffMembers.listAll({
        'schoolId': work.schoolId,
        'accountKind': 'human',
      }),
    ).wait;
    final valid = records
        .where(
          (r) =>
              r['classGroupId'] == group.id &&
              r['academicYearId'] == work.yearId &&
              r['classSubjectId'] == null &&
              r['assessmentId'] == null &&
              r['lessonSessionId'] == null &&
              (_school('ACCESS_CONTROL_READ') ||
                  r['staffId'] == work.member.actor),
        )
        .toList();
    final people =
        members
            .where(
              (s) =>
                  s['schoolId'] == work.schoolId && s['accountKind'] == 'human',
            )
            .toList()
          ..sort((a, b) => name(a).compareTo(name(b)));
    final active = {
      for (final row in people)
        if (row['isActive'] == true) row['id'] as String,
    };
    final target = valid.where((r) => r['id'] == targetId).firstOrNull;
    final permissions = <String>[];
    if (manage && mode == 'form' && (targetId == null || target != null)) {
      final catalog = await api.requestRoute<Json>(
        'GET',
        '/core/authorization/permission-catalog',
      );
      for (final row in rows(catalog['items'])) {
        if (row['staffAssignable'] == true &&
            (row['assignmentTargets'] as List).contains('class_group')) {
          permissions.add(row['permission']);
        }
      }
      task.throwIfCancelled();
      if (canLoad) {
        _member.value = target?['staffId'];
        responsibility.text = target?['responsibility'] ?? '';
        _original = (target?['permissions'] as List? ?? [])
            .whereType<String>()
            .where(permissions.contains)
            .toSet();
        _permissions.value = {..._original};
      }
    }
    return (
      records: valid,
      staff: {for (final p in people) p['id'] as String: name(p)},
      active: active,
      permissions: permissions,
      target: target,
    );
  }

  void open({Json? row, bool remove = false}) {
    if (!manage ||
        busy ||
        row != null && !data!.records.contains(row) ||
        remove && (row == null || !canRemove(row))) {
      return;
    }
    final fields = Map<String, dynamic>.of(list.uri.queryParametersAll)
      ..remove('modalTarget');
    fields['modal'] = remove ? 'delete-assignment' : 'form';
    if (row != null) fields['modalTarget'] = row['id'];
    list.page.shell.router.open(list.uri.replace(queryParameters: fields));
  }

  void cancel() {
    if (!busy && canLoad) list.page.dismiss();
  }

  Future<void> save() async {
    final model = data;
    if (!manage || busy || _saved || model == null || !editing && !deleting) {
      return;
    }
    final role = responsibility.text.trim();
    if (editing &&
        (role.isEmpty ||
            !model.active.contains(member) ||
            !selected.every(model.permissions.contains))) {
      _invalid.value = true;
      return;
    }
    _busy.value = true;
    _failed.value = false;
    final self =
        member == work.member.actor ||
        model.target?['staffId'] == work.member.actor;
    try {
      if (deleting) {
        await work.client.removeStaffAssignment({
          'staffAssignmentId': model.target!['id'],
        });
      } else {
        await work.client.assignStaff({
          'id': model.target?['id'] ?? _id,
          'classGroupId': group.id,
          'academicYearId': work.yearId,
          'staffId': member,
          'permissions': selected.toList(),
          'responsibility': role,
          'classSubjectId': null,
          'assessmentId': null,
          'lessonSessionId': null,
        });
      }
      if (!canLoad) return;
      _saved = true;
      list.page.dismiss();
      if (self) {
        unawaited(session.restore(selected: work.member, yearId: work.yearId));
      }
    } catch (_) {
      if (canLoad) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}
