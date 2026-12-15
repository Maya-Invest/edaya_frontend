import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../staff_access.dart';
import '../staff_profile_controller.dart';

typedef AccessSnapshot = ({
  StaffAccess catalog,
  List<Json> defaults,
  List<Json> bindings,
  List<Json> effective,
  List<Json> manual,
  Map<String, String> labels,
  Set<String> missing,
});

class StaffPermissionsController extends ReadController<AccessSnapshot> {
  StaffPermissionsController(this.person) : super(person.session, person.work);
  final StaffProfileController person;
  String get id => person.id;
  @override
  bool get canLoad =>
      current &&
      person.active &&
      person.page.permissions &&
      person.page.audit &&
      work.yearId != null;
  bool get manage => canLoad && person.page.assign && data != null;
  final _busy = LxVar(false), _failed = LxVar(false);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  final _expanded = LxVar<Set<String>>({}, isSensitive: true);
  bool expanded(String id) => _expanded.value.contains(id);
  void toggle(String id) => _expanded.value = expanded(id)
      ? ({..._expanded.value}..remove(id))
      : {..._expanded.value, id};
  String? get target =>
      person.page.shell.route.uri.queryParameters['modalTarget'];
  Json? manual(String? key) =>
      data?.manual.where((r) => r['id'] == key).firstOrNull;
  Json? binding(String? key) =>
      data?.bindings.where((r) => r['profileId'] == key).firstOrNull;
  String? get mode {
    if (!manage) return null;
    final key = person.page.shell.route.uri.queryParameters['modal'];
    return switch (key) {
      'default-scopes' => key,
      'apply-profile'
          when target == null || data!.catalog.profiles.containsKey(target) =>
        key,
      'remove-profile' when binding(target) != null => key,
      'add-permission' when target == null || manual(target) != null => key,
      'delete-permission' when manual(target) != null => key,
      _ => null,
    };
  }

  void action(String? mode, [String? key]) {
    if (!manage || busy) return;
    final page = person.page;
    final next = page.query
        .address(id: id, changes: {'modal': mode, 'modalTarget': key})
        .replace(pathSegments: ['', 'school', 'staff', id, 'permissions']);
    if (mode == null) {
      page.shell.router.replaceQuery(next);
    } else {
      page.shell.router.open(next);
    }
  }

  void saved() {
    if (!canLoad) return;
    if (mode != null) action(null);
    unawaited(person.page.invalidate());
    if (id == work.member.actor) {
      unawaited(session.restore());
    } else {
      unawaited(refresh());
    }
  }

  bool belongs(Json row) =>
      row['schoolId'] == work.schoolId &&
      row['staffId'] == id &&
      row['academicYearId'] == work.yearId;
  Json get lookup => {
    'schoolId': work.schoolId,
    'staffId': id,
    'academicYearId': work.yearId,
  };
  @override
  Future<AccessSnapshot> read(LevitTaskContext task) async {
    final api = work.client;
    final (catalog, defaults, profiles, effective, manual) = await (
      StaffAccess.load(work),
      api.staffPermissionScopeDefaults.listAll(lookup),
      api.staffPermissionProfileBindings.listAll(lookup),
      api.staffPermissionAssignments.listAll({...lookup, 'status': 'active'}),
      api.staffManualPermissionAssignments.listAll(lookup),
    ).wait;
    if (!canLoad ||
        [
          ...defaults,
          ...profiles,
          ...effective,
          ...manual,
        ].any((r) => !belongs(r))) {
      throw ApiError(403, null);
    }
    final bindings = profiles.toList()
      ..sort((a, b) => (a['sortOrder'] as num).compareTo(b['sortOrder']));
    final selected = rows(defaults.firstOrNull?['scopes'] ?? []);
    final keys = <String, Json>{};
    for (final row in [
      ...selected,
      for (final p in [...bindings, ...manual])
        ...rows(p['customScopes'] ?? []),
      for (final e in effective) ...rows(e['scopes'] ?? []),
    ]) {
      if (row['kind'] != 'school') keys[scopeKey(row)] = row;
    }
    final labels = <String, String>{};
    final missing = <String>{};
    for (int i = 0; i < keys.length; i += 100) {
      if (!canLoad) throw ApiError(403, null);
      final response = await api.requestRoute<Json>(
        'POST',
        '/core/authorization/scope-selections/render',
        body: {
          'academicYearId': work.yearId,
          'scopes': keys.values.skip(i).take(100).toList(),
        },
      );
      for (final item in rows(response['scopes'])) {
        final key = scopeKey(item['scope']);
        if (!keys.containsKey(key)) continue;
        labels[key] = item['label'];
        if (item['missing'] == true) missing.add(key);
      }
    }
    return (
      catalog: catalog,
      defaults: selected,
      bindings: bindings,
      effective: effective,
      manual: manual,
      labels: labels,
      missing: missing,
    );
  }

  List<Json> effective({String? binding, String? assignment, String? code}) => [
    for (final r in data!.effective)
      if ((binding == null || r['sourceProfileBindingId'] == binding) &&
          (assignment == null || r['sourceManualAssignmentId'] == assignment) &&
          (code == null || r['permission'] == code))
        ...rows(r['scopes']),
  ];
  String? shadowed(Json binding, String code) {
    for (final row in data!.bindings) {
      if (row['id'] == binding['id']) break;
      final profile = data!.catalog.profiles[row['profileId']];
      if (profile != null && profile.permissions.contains(code)) {
        return profile.name;
      }
    }
    return null;
  }

  Future<void> move(int index, int direction) async {
    if (!manage || busy || mode != null || direction.abs() != 1) return;
    final next = index + direction;
    final bindings = data!.bindings;
    if (index < 0 ||
        index >= bindings.length ||
        next < 0 ||
        next >= bindings.length) {
      return;
    }
    final ids = [for (final r in bindings) r['profileId'] as String];
    if (ids.toSet().length != ids.length) return;
    final item = ids.removeAt(index);
    ids.insert(next, item);
    _busy.value = true;
    _failed.value = false;
    try {
      await work.client.reorderStaffPermissionProfiles({
        'staffId': id,
        'academicYearId': work.yearId,
        'profileIds': ids,
      });
      if (canLoad) await refresh();
    } catch (_) {
      if (current) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}
