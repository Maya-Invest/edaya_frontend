import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'guardian_fields.dart';
import 'guardian_profile_controller.dart';

class GuardianEditorController extends LevitController {
  GuardianEditorController(this.directory, this.profile, this.deleting);
  final DirectoryController directory;
  final GuardianProfileController? profile;
  final bool deleting;
  bool get creating => profile == null;
  late final Json original = profile?.data ?? {};
  late final String id = original['id'] ?? newUuid();
  late final _uri = directory.shell.router.address;
  bool get active =>
      !isClosed &&
      directory.current &&
      directory.shell.router.address == _uri &&
      directory.work
          .scopes('PARENT_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  late final fields = {
    for (final key in [...identityFields, ...contactFields])
      key: own(TextEditingController(text: original[key])),
  };
  late final _initial = {
    for (final key in [
      ...notificationFields,
      'hasAccess',
      if (creating) 'sendAccountInvitation',
    ])
      key: original[key] as bool? ?? true,
  };
  late final _flags = own(
    LxVar<Map<String, bool>>(_initial, isSensitive: true),
  );
  Map<String, bool> get flags => _flags.value;
  final _busy = LxVar(false);
  final _failure = LxVar<int?>(null);
  final _errors = LxVar<Set<String>>({});
  bool get busy => _busy.value;
  int? get failure => _failure.value;
  Set<String> get errors => _errors.value;
  bool _saved = false;
  bool get dirty =>
      !deleting &&
      (fields.entries.any((e) => e.value.text != (original[e.key] ?? '')) ||
          flags.entries.any((e) => e.value != _initial[e.key]));
  @override
  void onInit() {
    super.onInit();
    final uri = _uri;
    final router = directory.shell.router;
    own(
      router.guardExit((next) async {
        if (!active || _saved || next == uri) return true;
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
  }

  void cancel() {
    if (!active || busy) return;
    if (creating) {
      directory.shell.router.replaceQuery(
        directory.query.address(id: directory.selected),
      );
    } else {
      profile!.dismiss();
    }
  }

  void toggle(String key) {
    if (!busy) _flags.value = {...flags, key: !flags[key]!};
  }

  void changed(String key) {
    if (errors.contains(key)) _errors.value = {...errors}..remove(key);
  }

  String value(String key) => fields[key]!.text.trim();
  Set<String> validate() => {
    if (value('lastName').isEmpty) 'lastName',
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
      'id': id,
      'requestId': id,
      'schoolId': directory.work.schoolId,
      'smsNotificationsEnabled': false,
    } else
      'guardianId': id,
    'firstName': value('firstName'),
    'lastName': value('lastName'),
    if (value('identifier').isNotEmpty) 'identifier': value('identifier'),
    for (final key in ['occupation', 'sourceFullName', ...contactFields])
      key: value(key).isEmpty
          ? null
          : key == 'sourceFullName'
          ? fields[key]!.text
          : value(key),
    ...flags,
  };
  Future<void> submit() async {
    if (!active || busy || _saved) return;
    if (!deleting) {
      _errors.value = validate();
      if (errors.isNotEmpty) return;
    }
    _busy.value = true;
    _failure.value = null;
    try {
      final client = directory.work.client;
      if (deleting) {
        await client.removeGuardian({'guardianId': id});
      } else if (creating) {
        await client.registerGuardian(payload());
      } else {
        await client.updateGuardianProfile(payload());
      }
      if (!active) return;
      _saved = true;
      if (creating || deleting) {
        unawaited(directory.invalidate());
        unawaited(scope?.findOrNull<ShellDataController>()?.refresh());
        if (creating) {
          directory.shell.router.replace(
            directory.query.address(id: id).toString(),
          );
        } else {
          directory.closeProfile();
        }
      } else {
        profile!.saved();
      }
    } catch (error) {
      if (!active) return;
      _failure.value = error is ApiError ? error.status : 0;
      if (failure == 401) unawaited(directory.session.restore());
    } finally {
      if (active) _busy.value = false;
    }
  }
}
