import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'school_event.dart';
import 'school_notifications_controller.dart';

enum SettingsFailure { stale, method, access, save }

class SettingsEditorController extends LevitController with LevitTasksMixin {
  SettingsEditorController(this.parent, this.mode, this.event, this.confirm);
  final SchoolNotificationsController parent;
  final SettingsEdit mode;
  final SchoolEvent? event;
  final Future<bool> Function(BuildContext) confirm;
  late final Json initial;
  final _draft = LxVar<Json>({}, isSensitive: true);
  final _methods = LxVar<LxStatus<Json>>(LxWaiting(), isSensitive: true);
  final _saving = LxVar(false);
  final _error = LxVar<SettingsFailure?>(null);
  bool _done = false;
  bool get saving => _saving.value;
  SettingsFailure? get error => _error.value;
  bool get current =>
      !isClosed &&
      parent.active &&
      parent.editor == mode &&
      parent.selected == event;
  bool get failed => _methods.value is LxError;
  bool get ready => mode != SettingsEdit.phone || _methods.value is LxSuccess;
  bool get dirty => !mapEquals(_draft.value, _baseline);
  bool get canSave =>
      dirty && ready && !saving && error != SettingsFailure.stale;
  String get locale => _draft.value['defaultLocale'];
  bool enabled(String key) => _draft.value[key] == true;
  bool available(String purpose, String method) => switch (_methods.value) {
    LxSuccess<Json>(:final value) =>
      method == 'whatsapp' && (value[purpose] as List).contains(method),
    _ => false,
  };
  String? reason(String purpose, String method) {
    final item = parent.adapters
        .where((a) => a['purpose'] == purpose && a['channel'] == method)
        .firstOrNull;
    if (item == null || item['configured'] != true || item['healthy'] == true) {
      return null;
    }
    return item['reason'];
  }

  static const purposes = ['business', 'invitation'];
  static const methods = ['sms', 'whatsapp'];
  // Existing SMS policy can be turned off, never enabled by this client.
  Iterable<String> visibleMethods(String purpose) =>
      methods.where((method) => method != 'sms' || enabled('$purpose.$method'));
  List<String> allowed(String purpose) =>
      methods.where((m) => enabled('$purpose.$m')).toList();
  String? preferred(String purpose) => _draft.value[purpose];
  late final Json _baseline;
  late final focus = own(FocusScopeNode());

  @override
  void onInit() {
    super.onInit();
    initial = parent.settings!;
    _baseline = switch (mode) {
      SettingsEdit.language => {'defaultLocale': initial['defaultLocale']},
      SettingsEdit.event => {
        for (final key in ['email', 'push', 'sms'])
          key: event!.enabled(initial).contains(key),
      },
      SettingsEdit.phone => _phoneDraft(initial),
    };
    _draft.value = {..._baseline};
    own(parent.shell.router.guardExit(_guard));
    if (mode == SettingsEdit.phone) unawaited(loadMethods());
  }

  static Json _phoneDraft(Json settings) {
    final result = <String, dynamic>{};
    for (final p in purposes) {
      final fallback =
          p == 'business' || settings['invitationSmsEnabled'] == true;
      final policy = settings['phonePolicy']?[p];
      final allowed = policy?['allowed'] ?? [if (fallback) 'sms'];
      for (final m in methods) {
        result['$p.$m'] = allowed.contains(m);
      }
      result[p] = policy == null
          ? (fallback ? 'sms' : null)
          : policy['default'];
    }
    return result;
  }

  Future<void> loadMethods() async {
    if (!current || saving) return;
    _methods.value = LxWaiting();
    await runLatestOrNull<void>('methods', (task) async {
      try {
        final data = await parent.work.client.getSchoolMessagingMethods(
          {},
          abortTrigger: task.cancelled,
        );
        if (task.isCancelled || !current) return;
        if (purposes.any((p) => data[p] is! List)) {
          throw const FormatException();
        }
        _methods.value = LxSuccess(data);
      } catch (e, trace) {
        if (current && !task.isCancelled) _methods.value = LxError(e, trace);
      }
    }, metadata: privateTask);
  }

  Future<bool> _guard(Uri next) async {
    if (_done || !current) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = parent
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && current && !saving;
  }

  void cancel() {
    if (current && !saving) parent.closeEditor();
  }

  void change(String key, Object? value) {
    if (saving || !current) return;
    _draft.value = {..._draft.value, key: value};
    if (error != SettingsFailure.stale) _error.value = null;
  }

  void toggle(String purpose, String method, bool value) {
    if (!ready || value && !available(purpose, method)) return;
    change('$purpose.$method', value);
    final allowedMethods = allowed(purpose);
    if (!allowedMethods.contains(preferred(purpose))) {
      change(purpose, allowedMethods.firstOrNull);
    }
  }

  Future<void> save() async {
    if (!canSave ||
        !current ||
        _done ||
        initial['schoolId'] != parent.work.schoolId) {
      return;
    }
    final patch = switch (mode) {
      SettingsEdit.language => {'defaultLocale': locale},
      SettingsEdit.phone => {
        'phonePolicy': {
          for (final p in purposes)
            p: {'allowed': allowed(p), 'default': preferred(p)},
        },
      },
      SettingsEdit.event => {
        'events': {
          event!.key: {
            'email': enabled('email'),
            'push': enabled('push'),
            'phone': enabled('sms'),
          },
        },
      },
    };
    _saving.value = true;
    _error.value = null;
    await runJoin<void>('save', (task) async {
      try {
        final data = await parent.work.client
            .updateSchoolNotificationConfiguration({
              'schoolId': parent.work.schoolId,
              'expectedUpdatedAt': ?initial['updatedAt'],
              ...patch,
            });
        if (task.isCancelled || !current) return;
        if (data['schoolId'] != parent.work.schoolId) {
          throw const FormatException();
        }
        _done = true;
        parent.apply(data);
      } catch (error) {
        if (task.isCancelled || !current) return;
        _error.value = switch (error) {
          ApiError(status: 409, body: final body)
              when body.toString().contains('method_unavailable') =>
            SettingsFailure.method,
          ApiError(status: 409) => SettingsFailure.stale,
          ApiError(status: 403) => SettingsFailure.access,
          _ => SettingsFailure.save,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(parent.session.restore());
        }
      } finally {
        if (!isClosed) _saving.value = false;
      }
    }, metadata: privateTask);
  }

  Future<void> reload() async {
    if (!await _guard(parent.shell.router.address) || !current) return;
    _done = true;
    parent.closeEditor();
    await parent.refresh();
  }
}
