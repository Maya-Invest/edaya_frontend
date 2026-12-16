import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'staff_controller.dart';
import 'staff_records.dart';

class StaffProfileController extends ProfileController {
  StaffProfileController(this.page, String id)
    : super(page, Destination.staff, id);
  final StaffController page;
  final _busy = LxVar(false);
  final _failure = LxVar<int?>(null);
  bool get busy => _busy.value;
  int? get failure => _failure.value;
  bool get active => current && page.selected == id && work.can('STAFF_READ');
  bool get manage => active && page.manage && data != null;
  bool get protected => data?['owner'] == true || id == work.member.actor;
  bool get canRemove => manage && !protected;
  bool get canChangeStatus => manage && !protected;
  bool get deleting => page.action == 'delete' && canRemove;
  bool get editing => page.action == 'edit-profile' && manage;
  String get displayName => data == null ? '' : name(data!);
  void edit() {
    if (manage && !busy) {
      page.shell.router.open(
        page.query.address(id: id, changes: {'modal': 'edit-profile'}),
      );
    }
  }

  void remove() {
    if (canRemove && !busy) {
      page.shell.router.open(
        page.query.address(id: id, changes: {'modal': 'delete'}),
      );
    }
  }

  void showPermissions() {
    if (active && page.audit && work.yearId != null) {
      page.shell.router.open(
        page.query
            .address(id: id)
            .replace(pathSegments: ['', 'school', 'staff', id, 'permissions']),
      );
    }
  }

  void showProfile() => page.shell.router.open(page.query.address(id: id));
  void saved() {
    if (!active) return;
    if (id == work.member.actor) {
      unawaited(scope?.findOrNull<ShellDataController>()?.refreshProfile());
    }
    unawaited(page.invalidate());
    unawaited(refresh());
    if (page.action != null) page.dismiss();
  }

  Future<void> photo(String path) async {
    if (!manage || busy) throw ApiError(403, null);
    await work.client.updateStaffMemberProfile({
      'staffId': id,
      'photoUrl': path,
    });
    if (active) saved();
  }

  Future<void> status(bool enabled) async {
    if (!canChangeStatus || busy) return;
    final previous = data!;
    _busy.value = true;
    _failure.value = null;
    publish({...previous, 'isActive': enabled});
    try {
      final result = await work.client.updateStaffMemberStatus({
        'staffId': id,
        'isActive': enabled,
      });
      if (!active) return;
      if (result['id'] != id ||
          result['schoolId'] != work.schoolId ||
          result['isActive'] != enabled) {
        throw ApiError(409, null);
      }
      page.rosterChanged();
    } catch (error) {
      if (!active) return;
      publish(previous);
      _failure.value = error is ApiError ? error.status : 0;
    } finally {
      if (active) _busy.value = false;
    }
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final result = await work.client.getStaffProfile({
      'staffId': id,
      'schoolId': work.schoolId,
    }, abortTrigger: task.cancelled);
    final profile = result['profile'] as Json?;
    if (profile == null || profile['staff'] == null) throw ApiError(404, null);
    final row = StaffRecords(
      work.schoolId,
      profile,
    ).member(profile['staff'] as Json);
    if (!active || row['id'] != id || row['accountKind'] == 'service') {
      throw ApiError(403, null);
    }
    return row;
  }
}
