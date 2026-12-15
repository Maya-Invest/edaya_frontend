import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profile_service.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../staff_access.dart';
import 'staff_permissions_controller.dart';

class StaffPermissionEditorController extends LevitController {
  StaffPermissionEditorController(this.page, this.mode, this.target);
  final StaffPermissionsController page;
  final String mode;
  final String? target;
  bool get manual => mode == 'add-permission' || mode == 'delete-permission';
  bool get removing => mode == 'delete-permission' || mode == 'remove-profile';
  bool get defaults => mode == 'default-scopes';
  bool get active =>
      !isClosing &&
      !isClosed &&
      page.manage &&
      page.mode == mode &&
      page.target == target;
  late final data = page.data!;
  late final original = manual ? page.manual(target) : page.binding(target);
  late final id = original?['id'] ?? newUuid();
  late final _key = own(
    LxVar<String?>(
      manual ? (original?['permission'] as String?) : target,
      isSensitive: true,
    ),
  );
  late final _status = own(LxVar<String>(original?['status'] ?? 'active'));
  late final _scopes = own(
    LxVar<List<Json>>(
      defaults ? data.defaults : rows(original?['customScopes'] ?? []),
      isSensitive: true,
    ),
  );
  late final _useDefault = own(
    LxVar<bool>(original?['useDefaultScopes'] ?? true),
  );
  late final start = own(
    TextEditingController(text: local(original?['startsAt'])),
  );
  late final end = own(TextEditingController(text: local(original?['endsAt'])));
  final _busy = LxVar(false);
  final _failure = LxVar<int?>(null);
  final _impact = LxVar<Impact?>(null, isSensitive: true);
  Impact? get impact => _impact.value;
  bool get busy => _busy.value;
  int? get failure => _failure.value;
  bool get useDefault => _useDefault.value;
  String? get key => _key.value;
  String get status => _status.value;
  List<Json> get scopes => _scopes.value;
  ScopePolicy get policy => defaults
      ? ScopePolicy(resourceKinds, false)
      : data.catalog.policy(
          manual
              ? (<String>[?key])
              : data.catalog.profiles[key]?.permissions ?? [],
        );
  bool get resources => policy.grains.isNotEmpty;
  bool _done = false;
  String? _snapshot;
  late final String _initial;
  static String local(String? value) {
    if (value == null || value.isEmpty) return '';
    final date = DateTime.tryParse(value)?.toLocal();
    return date == null
        ? ''
        : date.toIso8601String().split('.').first.replaceFirst('T', ' ');
  }

  static String? instant(String text, String? previous) {
    final value = text.trim().replaceFirst('T', ' ');
    if (value.isEmpty) return null;
    if (value == local(previous)) return previous;
    final parsed = DateTime.tryParse(value);
    if (parsed == null || parsed.isUtc) return null;
    final roundtrip = parsed
        .toIso8601String()
        .split('.')
        .first
        .replaceFirst('T', ' ');
    if (value != roundtrip && '$value:00' != roundtrip) return null;
    return parsed.toUtc().toIso8601String();
  }

  String get _signature =>
      jsonEncode([key, scopes, useDefault, status, start.text, end.text]);
  @override
  void onInit() {
    super.onInit();
    _initial = _signature;
    final router = page.person.page.shell.router;
    final location = router.address;
    own(
      router.guardExit((next) async {
        if (!active || _done || next == location) return true;
        if (busy) return false;
        if (removing || _signature == _initial) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !busy;
      }),
    );
  }

  void changed() {
    _failure.value = null;
    _impact.value = null;
    _snapshot = null;
  }

  void choose(String? value) {
    if (!active ||
        busy ||
        value == null ||
        value == key ||
        removing ||
        defaults) {
      return;
    }
    if (manual
        ? !data.catalog.assignable.contains(value)
        : !data.catalog.profiles.containsKey(value)) {
      return;
    }
    _key.value = value;
    final existing = manual ? null : page.binding(value);
    _scopes.value = rows(existing?['customScopes'] ?? []);
    _useDefault.value = existing?['useDefaultScopes'] ?? true;
    changed();
  }

  void setScopes(List<Json> choices) {
    if (!busy) {
      _scopes.value = choices;
      changed();
    }
  }

  void toggle() {
    if (!busy) {
      _useDefault.value = !useDefault;
      changed();
    }
  }

  void setStatus(String? next) {
    if (next != null && !busy) {
      _status.value = next;
      changed();
    }
  }

  void cancel() {
    if (!busy && active) page.action(null);
  }

  Json? command() {
    final identity = {'academicYearId': page.work.yearId, 'staffId': page.id};
    if (removing) {
      return manual ? {'assignmentId': id} : {...identity, 'profileId': target};
    }
    if (!policy.valid(scopes)) return null;
    if (defaults) return {...identity, 'scopes': scopes};
    final dataFields = {
      ...identity,
      'useDefaultScopes': resources && useDefault,
      'customScopes': resources ? scopes : [],
    };
    if (!manual) {
      return data.catalog.profiles.containsKey(key)
          ? {...dataFields, 'profileId': key}
          : null;
    }
    if (!data.catalog.assignable.contains(key) ||
        !const {'active', 'inactive', 'expired'}.contains(status)) {
      return null;
    }
    final a = instant(start.text, original?['startsAt']),
        b = instant(end.text, original?['endsAt']);
    if ((start.text.trim().isNotEmpty && a == null) ||
        (end.text.trim().isNotEmpty && b == null) ||
        (a != null &&
            b != null &&
            DateTime.parse(a).isAfter(DateTime.parse(b)))) {
      return null;
    }
    return {
      ...dataFields,
      'schoolId': page.work.schoolId,
      'id': id,
      'permission': key,
      'status': status,
      'startsAt': a,
      'endsAt': b,
    };
  }

  Future<void> submit() async {
    if (!active || _done || busy) return;
    final body = command();
    if (body == null) {
      _failure.value = 400;
      return;
    }
    final signature = _signature;
    final preview = !removing && (_snapshot != signature || impact == null);
    final input = {...body, if (preview) 'previewOnly': true};
    final api = page.work.client;
    _busy.value = true;
    _failure.value = null;
    try {
      final result = await switch (mode) {
        'default-scopes' => api.configureStaffPermissionScopeDefaults(input),
        'apply-profile' => api.applyStaffPermissionProfile(input),
        'add-permission' => api.assignStaffPermission(input),
        'delete-permission' => api.removeStaffPermission(input),
        'remove-profile' => api.removeStaffPermissionProfile(input),
        _ => throw StateError('Unknown command'),
      };
      if (!active) return;
      if (preview) {
        if (!page.belongs(result)) throw ApiError(403, null);
        final report = result['resolution'] as Json;
        if (rows(report['changes']).any(
          (r) =>
              r['staffId'] != page.id ||
              r['academicYearId'] != page.work.yearId,
        )) {
          throw ApiError(403, null);
        }
        final review = await PermissionProfileService(
          page.work,
          () => active,
        ).renderImpact(report);
        if (!active || _signature != signature) return;
        _snapshot = signature;
        _impact.value = review;
      } else {
        _done = true;
        page.saved();
      }
    } catch (error) {
      if (active) _failure.value = error is ApiError ? error.status : 0;
    } finally {
      if (!isClosed && !isClosing) _busy.value = false;
    }
  }
}
