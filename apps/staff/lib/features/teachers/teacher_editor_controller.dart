import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';

import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teachers_controller.dart';
import 'teacher_profile_controller.dart';

class TeacherEditorController extends LevitController {
  TeacherEditorController(this.directory, this.profile, this.deleting);
  final TeachersController directory;
  final TeacherProfileController? profile;
  final bool deleting;
  bool get creating => profile == null;
  late final Json original = profile?.data ?? {};
  late final String id = original['id'] ?? newUuid();
  late final _uri = directory.shell.router.address;
  bool get active =>
      !isClosed &&
      !isClosing &&
      directory.current &&
      directory.shell.router.address == _uri &&
      directory.manage;
  late final fields = {
    for (final key in [
      'firstName',
      'lastName',
      'identifier',
      'sourceFullName',
      'phone',
      'email',
    ])
      key: own(TextEditingController(text: original[key])),
  };
  final _invite = LxVar(true);
  bool get canInvite => creating && directory.canInvite;
  bool get invite => _invite.value;
  void toggleInvite() {
    if (canInvite && !busy) _invite.value = !invite;
  }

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
          !invite);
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
        directory.query
            .address(id: directory.selected)
            .replace(path: directory.shell.router.address.path),
      );
    } else {
      profile!.dismiss();
    }
  }

  void changed(String key) {
    if (errors.contains(key)) _errors.value = {...errors}..remove(key);
  }

  String value(String key) => fields[key]!.text.trim();
  Set<String> validate() => {
    if (value('firstName').isEmpty) 'firstName',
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
      'isActive': true,
    } else
      'teacherId': id,
    'firstName': value('firstName'),
    'lastName': value('lastName'),
    if (value('identifier').isNotEmpty) 'identifier': value('identifier'),
    for (final key in ['sourceFullName', 'email', 'phone'])
      key: value(key).isEmpty
          ? null
          : key == 'sourceFullName'
          ? fields[key]!.text
          : value(key),
  };
  Future<void> submit(String language) async {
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
        await client.removeTeacher({'teacherId': id});
      } else if (creating) {
        await client.registerTeacher(payload());
        if (active && canInvite && invite && value('email').isNotEmpty) {
          try {
            await client.sendAccountInvitation({
              'locale': language,
              'contactChannel': 'email',
              'kind': 'teacher',
              'targetId': id,
              'contactValue': value('email'),
            });
          } catch (_) {
            if (active) directory.unsent = id;
          }
        }
      } else {
        await client.updateTeacherProfile(payload());
      }
      if (!active) return;
      _saved = true;
      if (creating || deleting) {
        unawaited(directory.refresh());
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
