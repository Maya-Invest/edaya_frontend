import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profile_service.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'staff_controller.dart';
import 'staff_profile_controller.dart';
import 'staff_access.dart';
import 'staff_records.dart';

class StaffEditorController extends LevitController {
  StaffEditorController(this.page, this.profile, this.deleting);
  final StaffController page;
  final StaffProfileController? profile;
  final bool deleting;
  bool get creating => profile == null;
  late final uri = page.shell.router.address;
  late final Json original = profile?.data ?? {};
  late final String id = profile?.id ?? newUuid();
  bool get active =>
      !isClosing &&
      !isClosed &&
      page.manage &&
      page.shell.router.address == uri;
  bool get canAssign => creating && page.assign;
  late final fields = {
    for (final key in ['firstName', 'lastName', 'identifier', 'email', 'phone'])
      key: own(TextEditingController(text: original[key])),
  };
  final _roles = LxVar<List<String>>(standardRoles);
  final _access = LxVar<StaffAccess?>(null, isSensitive: true);
  final _loading = LxVar(false), _catalogIssue = LxVar(false);
  final _busy = LxVar(false), _registered = LxVar(false);
  final _invite = LxVar(true), _defaults = LxVar(true);
  final _failure = LxVar<int?>(null);
  final _errors = LxVar<Set<String>>({});
  final _role = LxVar('secretary', isSensitive: true);
  final _profileId = LxVar<String?>(null, isSensitive: true);
  final _scopes = LxVar<List<Json>>([], isSensitive: true);
  String _initialRole = 'secretary';
  bool _saved = false;
  bool get loading => _loading.value;
  bool get catalogIssue => _catalogIssue.value;
  bool get busy => _busy.value;
  bool get registered => _registered.value;
  bool get invite => _invite.value;
  bool get defaults => _defaults.value;
  int? get failure => _failure.value;
  Set<String> get errors => _errors.value;
  List<String> get roles => _roles.value;
  String get role => _role.value;
  List<Json> get scopes => _scopes.value;
  List<PermissionProfile> get profiles =>
      _access.value?.profiles.values.toList() ?? [];
  PermissionProfile? get selected => _access.value?.profiles[_profileId.value];
  ScopePolicy get policy =>
      _access.value?.policy(selected?.permissions ?? []) ??
      ScopePolicy({}, false);
  bool get dirty =>
      !deleting &&
      !registered &&
      (fields.entries.any((e) => e.value.text != (original[e.key] ?? '')) ||
          role != _initialRole ||
          !invite ||
          selected != null);
  @override
  void onInit() {
    super.onInit();
    final router = page.shell.router;
    final start = uri;
    own(
      router.guardExit((next) async {
        if (!active || _saved || next == start) return true;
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
            active &&
            !busy;
      }),
    );
    if (!deleting) unawaited(load());
  }

  Future<void> load() async {
    if (!active || loading || busy) return;
    _loading.value = true;
    _catalogIssue.value = false;
    try {
      final options = await StaffAccess.roles(page.work);
      if (!active) return;
      final previous = original['profileRole'] as String?;
      final initial =
          previous ??
          (creating
              ? (options.contains('secretary') ? 'secretary' : options.first)
              : 'staff');
      _roles.value = {...options, initial}.toList();
      if (role == _initialRole) _role.value = initial;
      _initialRole = initial;
      if (canAssign) {
        final access = await StaffAccess.load(page.work);
        if (active) _access.value = access;
      }
    } catch (_) {
      if (active) _catalogIssue.value = true;
    } finally {
      if (active) _loading.value = false;
    }
  }

  void setRole(String? value) {
    if (value != null && roles.contains(value) && !busy && !registered) {
      _role.value = value;
    }
  }

  void assign(String? id) {
    if (!canAssign || busy || registered) return;
    _profileId.value = id;
    _scopes.value = [];
    _defaults.value = true;
  }

  void setScopes(List<Json> values) {
    if (!busy && canAssign) _scopes.value = values;
  }

  void toggleDefaults() => _defaults.value = !defaults;
  void toggleInvite() => _invite.value = !invite;
  void changed(String key) {
    if (errors.contains(key)) _errors.value = {...errors}..remove(key);
  }

  void cancel() {
    if (!active || busy) return;
    if (registered) {
      page.opened(id);
    } else {
      page.dismiss();
    }
  }

  String value(String key) => fields[key]!.text.trim();
  Set<String> validate() => {
    for (final key in ['firstName', 'lastName'])
      if (value(key).isEmpty) key,
    if (value('identifier').isNotEmpty &&
        !RegExp(
          r'^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*$',
        ).hasMatch(value('identifier')))
      'identifier',
    if (value('email').isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value('email')))
      'email',
  };
  Json payload() => {
    if (creating) ...{
      'schoolId': page.work.schoolId,
      'id': id,
      'requestId': id,
      'accountKind': 'human',
      'isActive': true,
      'serviceElevated': false,
      'sendAccountInvitation': invite,
    } else
      'staffId': id,
    'firstName': value('firstName'),
    'lastName': value('lastName'),
    for (final key in ['email', 'phone'])
      key: value(key).isEmpty ? null : value(key),
    if (value('identifier').isNotEmpty) 'identifier': value('identifier'),
    if (creating || role != _initialRole) 'profileRole': role,
  };
  Future<void> submit() async {
    if (!active || busy || _saved || loading) return;
    if (!deleting) {
      _errors.value = validate();
      if (errors.isNotEmpty) return;
      if (_profileId.value != null &&
          (!canAssign || selected == null || !policy.valid(scopes))) {
        _failure.value = 422;
        return;
      }
    }
    _busy.value = true;
    _failure.value = null;
    try {
      final api = page.work.client;
      if (deleting) {
        if (profile?.canRemove != true) return;
        await api.removeStaffMember({'staffId': id});
        if (!active) return;
        _saved = true;
        page.rosterChanged();
        page.shell.router.replace(page.query.address().toString());
      } else if (creating) {
        if (!registered) {
          await api.registerStaffMember(payload());
          if (!active) return;
          _registered.value = true;
          page.rosterChanged();
        }
        if (selected case final binding?) {
          if (!canAssign) throw ApiError(403, null);
          await api.applyStaffPermissionProfile({
            'staffId': id,
            'profileId': binding.id,
            'academicYearId': page.work.yearId,
            'customScopes': scopes,
            'useDefaultScopes': policy.grains.isNotEmpty && defaults,
          });
          if (!active) return;
        }
        _saved = true;
        page.opened(id);
      } else {
        await api.updateStaffMemberProfile(payload());
        if (!active) return;
        _saved = true;
        profile!.saved();
      }
    } catch (error) {
      if (active) {
        _failure.value = error is ApiError ? error.status : 0;
        if (failure == 401) unawaited(page.session.restore());
      }
    } finally {
      if (active) _busy.value = false;
    }
  }
}
