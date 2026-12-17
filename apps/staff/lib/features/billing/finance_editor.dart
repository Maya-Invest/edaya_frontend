import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'billing_service.dart';

enum EntryIssue { denied, invalid, conflict, uncertain }

/// A route-owned draft. A lost response keeps the exact Rust command ID
/// and body until an authoritative response can be obtained.
abstract class FinanceEditor<T extends Object> extends ReadController<T> {
  FinanceEditor(this.shell, this.confirm, this.cancel, this.saved)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final Future<bool> Function(BuildContext) confirm;
  final VoidCallback cancel, saved;
  late final service = BillingService(work);
  late final money = service.fees.currency;
  final _draft = LxVar(<String, String>{}, isSensitive: true);
  final _issue = LxVar<EntryIssue?>(null);
  final _busy = LxVar(false);
  final fields = <String, TextEditingController>{};
  late Map<String, String> _initial;
  Json? _attempt;
  bool _saved = false;
  EntryIssue? get issue => _issue.value;
  bool get busy => _busy.value;
  bool get locked => busy || issue == EntryIssue.uncertain;
  bool get dirty => !mapEquals(_initial, _draft.value);
  String value(String key) => _draft.value[key]?.trim() ?? '';
  TextEditingController field(String key) => fields.putIfAbsent(
    key,
    () => own(TextEditingController(text: value(key))),
  );
  Map<String, String> initial();
  void change(String key, String input) {
    if (locked) return;
    _draft.value = {..._draft.value, key: input};
    _attempt = null;
    _issue.value = null;
  }

  @override
  void onInit() {
    _initial = initial();
    _draft.value = {..._initial};
    super.onInit();
    own(shell.router.guardExit(_exit));
  }

  Future<bool> _exit(Uri next) async {
    if (!active || _saved) return true;
    if (busy) return false;
    if (!dirty && issue != EntryIssue.uncertain) return true;
    final context = shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && active && !busy;
  }

  bool get active;
  bool get valid;
  bool get ready => active && !_saved && !busy && data != null && valid;
  Json payload(String request);
  Future<void> send(Json body);
  Future<void> submit() async {
    if (!ready) return;
    await runJoin<void>('finance-entry', (task) async {
      if (!ready) return;
      _busy.value = true;
      try {
        await send(_attempt ??= payload(newUuid()));
        if (!active || task.isCancelled) return;
        _saved = true;
        saved();
      } catch (e) {
        if (!active || task.isCancelled) return;
        _issue.value = switch (e) {
          ApiError(status: 401 || 403) => EntryIssue.denied,
          ApiError(status: 400 || 422) => EntryIssue.invalid,
          ApiError(status: 404 || 409) => EntryIssue.conflict,
          _ => EntryIssue.uncertain,
        };
      } finally {
        if (current && !task.isCancelled) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}
