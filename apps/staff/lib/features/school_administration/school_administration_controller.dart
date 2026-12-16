import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

enum AdminAction { preferences, notifications, transfer, resend, revoke }

enum AdminError { conflict, denied, invalid, failed }

const channels = ['email', 'sms', 'whatsapp', 'push'];
const policyKeys = ['automaticInvitations', 'teacherCodes'];
typedef EditTarget = ({AdminAction action, Json? row});
typedef AdminData = ({
  bool owner,
  bool active,
  Json? settings,
  List<Json> transfers,
});

class SchoolAdministrationController extends ReadController<AdminData> {
  SchoolAdministrationController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  Uri get uri => shell.router.address;
  String get tab => switch (uri.queryParameters['tab']) {
    'support' => 'support',
    'ownership' => 'ownership',
    _ => 'preferences',
  };
  @override
  bool get canLoad =>
      work.can('WORKSPACE_ACCESS') &&
      work
          .scopes('ACCESS_CONTROL_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  bool get active => current && canLoad && shell.route.milestone?.id == 'R082';
  final _editing = LxVar<EditTarget?>(null, isSensitive: true);
  EditTarget? get editing => _editing.value;
  final _saved = LxVar(false);
  bool get saved => _saved.value;
  bool get owner => data?.owner == true;

  // Keep the label in its slot during the tab's read. Only current data
  // authorizes a transfer or exposes any settings or transfer records.
  bool _hadOwnershipTab = false;
  bool get showOwnershipTab =>
      owner || (_hadOwnershipTab && state.value is LxWaiting);
  @override
  void publish(AdminData value) {
    _hadOwnershipTab = value.owner;
    super.publish(value);
  }

  Json get effective => data!.settings!['effective'];
  Json get preferences => data!.settings!['preferences'];
  bool allowed(String channel) =>
      effective['allowedChannels'].contains(channel);
  String channelState(String channel) {
    if (!allowed(channel)) return 'locked';
    final config = effective['notifications'];
    if (config == null) return 'allowed';
    if (config['preferred'] == channel) return 'preferred';
    return (config['enabled'] as List).contains(channel) ? 'allowed' : 'off';
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => tab), (value) {
      if (!active) return;
      _editing.value = null;
      _saved.value = false;
      unawaited(refresh());
    });
  }

  Future<Json> request(String path, [Json body = const {}]) =>
      work.client.requestRoute<Json>(
        'POST',
        '/core/school-administration/$path',
        body: body,
      );
  @override
  Future<AdminData> read(LevitTaskContext task) async {
    final selected = tab;
    final context = await request('support/context');
    if (context['schoolId'] != work.schoolId || !active || tab != selected) {
      throw ApiError(403, null);
    }
    final owner = context['isOwner'] == true;
    final enabled = context['active'] == true;
    Json? settings;
    List<Json> transfers = [];
    if (selected == 'preferences' && enabled) {
      settings = await request('preferences/get');
      if (settings['effective']['schoolId'] != null &&
          settings['effective']['schoolId'] != work.schoolId) {
        throw ApiError(403, null);
      }
    }
    if (selected == 'ownership' && owner) {
      transfers = rows((await request('ownership/list'))['items']);
      if (transfers.any((r) => r['schoolId'] != work.schoolId)) {
        throw ApiError(403, null);
      }
    }
    return (
      owner: owner,
      active: enabled,
      settings: settings,
      transfers: transfers,
    );
  }

  void select(String value) {
    if (!active ||
        editing != null ||
        value == tab ||
        !{'support', 'preferences', if (owner) 'ownership'}.contains(value)) {
      return;
    }
    final query = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (k, _) => const {'case', 'offset', 'schoolId', 'refresh'}.contains(k),
      );
    query['tab'] = value;
    shell.router.open(uri.replace(queryParameters: query));
  }

  bool permits(AdminAction action, Json? row) {
    if (!active || data == null || !data!.active) return false;
    return switch (action) {
      AdminAction.preferences || AdminAction.notifications =>
        tab == 'preferences' &&
            data!.settings != null &&
            (action == AdminAction.preferences || owner),
      AdminAction.transfer => tab == 'ownership' && owner,
      AdminAction.resend || AdminAction.revoke =>
        tab == 'ownership' &&
            owner &&
            row != null &&
            data!.transfers.contains(row) &&
            row['status'] == 'pending',
    };
  }

  void edit(AdminAction action, [Json? row]) {
    if (editing != null || !permits(action, row)) return;
    _saved.value = false;
    _editing.value = (action: action, row: row);
  }

  void close({bool success = false}) {
    if (!active) return;
    _editing.value = null;
    _saved.value = success;
    if (success) unawaited(refresh());
  }
}

class AdminEditorController extends LevitController with LevitTasksMixin {
  AdminEditorController(this.page, this.target, this.confirm)
    : snapshot = page.data!;
  final SchoolAdministrationController page;
  final EditTarget target;
  final AdminData snapshot;
  final Future<bool> Function(BuildContext) confirm;
  AdminAction get action => target.action;
  bool get active =>
      !isClosed &&
      page.editing == target &&
      page.data == snapshot &&
      page.permits(action, target.row);
  final _saving = LxVar(false);
  final _error = LxVar<AdminError?>(null);
  bool get saving => _saving.value;
  AdminError? get error => _error.value;
  late final _policies = own(
    LxVar<Json>({
      for (final key in policyKeys) key: snapshot.settings?['preferences'][key],
    }),
  );
  String policy(String key) => _policies.value[key]?.toString() ?? 'inherit';
  void choose(String key, String? value) {
    if (!saving &&
        policyKeys.contains(key) &&
        const ['inherit', 'true', 'false'].contains(value)) {
      _policies.value = {..._policies.value, key: bool.tryParse(value!)};
    }
  }

  late final _enabled = own(
    LxVar<Set<String>>(
      ((snapshot.settings?['preferences']['notifications']?['enabled']
                  as List?) ??
              channels)
          .cast<String>()
          .toSet(),
    ),
  );
  late final _preferred = own(
    LxVar<String?>(
      snapshot.settings?['preferences']['notifications']?['preferred'],
    ),
  );
  bool enabled(String key) => _enabled.value.contains(key);
  List<String> get allowed =>
      channels.where(page.allowed).where(enabled).toList();
  String? get preferred => _preferred.value;
  void toggle(String key, bool checked) {
    if (saving || !channels.contains(key) || !page.allowed(key)) return;
    final values = {..._enabled.value};
    if (checked) {
      values.add(key);
    } else {
      values.remove(key);
      if (preferred == key) _preferred.value = null;
    }
    _enabled.value = values;
  }

  void prefer(String? key) {
    if (!saving && (key == null || allowed.contains(key))) {
      _preferred.value = key;
    }
  }

  final _email = LxVar('', isSensitive: true);
  final _locale = LxVar('fr');
  final _retain = LxVar(false);
  String get locale => _locale.value;
  bool get retain => _retain.value;
  void emailChanged(String value) => _email.value = value.trim();
  void setLocale(String? value) {
    if (value == 'fr' || value == 'en') _locale.value = value!;
  }

  void setRetain(bool? value) => _retain.value = value == true;
  Json get _input => switch (action) {
    AdminAction.notifications || AdminAction.preferences => {
      'revision': snapshot.settings!['revision'],
      'preferences': {
        ..._policies.value,
        if (action == AdminAction.notifications)
          'notifications': {
            'enabled': channels.where(enabled).toList(),
            'preferred': preferred,
          },
      },
    },
    AdminAction.transfer => {
      'email': _email.value,
      'locale': locale,
      'retainOutgoingStaff': retain,
    },
    AdminAction.resend || AdminAction.revoke => {
      'id': target.row!['id'],
      'revision': target.row!['revision'],
      'action': action.name,
    },
  };
  String get _path => switch (action) {
    AdminAction.preferences ||
    AdminAction.notifications => 'preferences/update',
    AdminAction.transfer => 'ownership/start',
    _ => 'ownership/act',
  };
  late final String _original;
  String? _signature;
  String _id = newUuid();
  bool get dirty => _original != jsonEncode(_input);
  bool get valid =>
      active &&
      !saving &&
      error != AdminError.conflict &&
      switch (action) {
        AdminAction.preferences => dirty,
        AdminAction.notifications =>
          dirty && (preferred != null || allowed.isEmpty),
        AdminAction.transfer => RegExp(
          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
        ).hasMatch(_email.value),
        _ => true,
      };
  @override
  void onInit() {
    super.onInit();
    _original = jsonEncode(_input);
    own(page.shell.router.guardExit((_) => canLeave()));
  }

  Future<bool> canLeave() async {
    if (!active) return true;
    if (saving) return false;
    if (!dirty) return true;
    final c = page
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return c != null && await confirm(c) && active && !saving;
  }

  Future<void> cancel() async {
    if (await canLeave() && active) page.close();
  }

  Future<void> save() async {
    if (!valid) return;
    final input = _input;
    final signature = jsonEncode(input);
    if (_signature != signature) {
      _signature = signature;
      _id = newUuid();
    }
    _saving.value = true;
    _error.value = null;
    await runJoin<void>('write', (task) async {
      try {
        final response = await page.request(_path, {
          ...input,
          'requestId': _id,
        });
        if (!active || task.isCancelled) return;
        if (response['schoolId'] != null &&
            response['schoolId'] != page.work.schoolId) {
          throw ApiError(403, null);
        }
        page.close(success: true);
      } catch (e) {
        if (!active || task.isCancelled) return;
        _error.value = switch (e) {
          ApiError(status: 403 || 401) => AdminError.denied,
          ApiError(status: 409) => AdminError.conflict,
          ApiError(status: 400 || 422) => AdminError.invalid,
          _ => AdminError.failed,
        };
        if (e is ApiError && e.status == 401) unawaited(page.session.restore());
      } finally {
        if (!isClosed) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
