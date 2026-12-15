import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

enum InvitationAction { delivery, revoke }

enum InvitationIssue { invalid, unavailable, failed }

typedef Invitations = ({
  List<Json> history,
  List<String> methods,
  bool unavailable,
});

class AccountInvitationsController extends ReadController<Invitations> {
  AccountInvitationsController(this.directory, this.kind, this.person)
    : super(directory.session, directory.work);
  final DirectoryController directory;
  final String kind;
  final Json person;
  String get id => person['id'];
  bool get linked => person['subjectId'] != null;
  bool get manage =>
      current &&
      directory.selected == id &&
      person['schoolId'] == work.schoolId &&
      work
          .scopes('ACCESS_CONTROL_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  @override
  bool get canLoad => manage;
  final _busy = LxVar(false), _history = LxVar(false);
  final _action = LxVar<InvitationAction?>(null);
  final _issue = LxVar<InvitationIssue?>(null);
  final _method = LxVar('email');
  late final address = own(TextEditingController());
  String _initial = '';
  bool get busy => _busy.value;
  bool get history => _history.value;
  InvitationIssue? get issue => _issue.value;
  InvitationAction? get action => _action.value;
  String get method => _method.value;
  List<String> get methods => data?.methods ?? [];
  Json? get pending => linked
      ? null
      : data?.history
            .where(
              (row) =>
                  const {'pending', 'reissue_required'}.contains(row['status']),
            )
            .firstOrNull;
  String get status => linked ? 'linked' : pending?['status'] ?? 'unlinked';
  bool get keep =>
      pending != null &&
      (pending!['contactChannel'] == 'email') == (method == 'email');
  @override
  void onInit() {
    super.onInit();
    final router = directory.shell.router;
    own(
      router.guardExit((_) async {
        if (!manage) return true;
        if (busy) return false;
        if (action != InvitationAction.delivery || address.text == _initial) {
          return true;
        }
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            manage &&
            !busy;
      }),
    );
  }

  Future<List<String>> _options([String? phone]) async {
    final result = await work.client.getInvitationPhoneOptions({
      'destination': ?phone,
    });
    return [
      if (result['email'] == true) 'email',
      for (final m in (result['methods'] as List))
        if (m == 'sms' || m == 'whatsapp') m as String,
    ];
  }

  @override
  Future<Invitations> read(LevitTaskContext task) async {
    final rows = await work.client.accountInvitations.listAll({
      'kind': kind,
      'targetId': id,
    });
    if (rows.any(
          (row) =>
              row['targetId'] != id ||
              row['schoolId'] != work.schoolId ||
              row['kind'] != kind,
        ) ||
        !manage) {
      throw ApiError(403, null);
    }
    rows.sort(
      (a, b) => b['createdAt'].toString().compareTo(a['createdAt'].toString()),
    );
    try {
      return (
        history: rows,
        methods: linked ? <String>[] : await _options(),
        unavailable: false,
      );
    } catch (_) {
      return (history: rows, methods: <String>[], unavailable: true);
    }
  }

  void toggleHistory() => _history.value = !history;
  void open(InvitationAction next) {
    if (!manage || linked || busy || data == null) return;
    _issue.value = null;
    if (next == InvitationAction.delivery) {
      if (methods.isEmpty) return;
      final preferred = pending == null
          ? (person['email'] != null ? 'email' : methods.last)
          : pending!['contactChannel'] == 'email'
          ? 'email'
          : pending!['phoneMethod'] ?? 'sms';
      _method.value = methods.contains(preferred) ? preferred : methods.first;
      _prefill();
    }
    _action.value = next;
  }

  void _prefill() => address.text = _initial = keep
      ? ''
      : person[method == 'email' ? 'email' : 'phone'] ?? '';
  void choose(String value) {
    if (!methods.contains(value) || busy) return;
    final previous = method;
    _method.value = value;
    _issue.value = null;
    if ((previous == 'email') != (value == 'email')) _prefill();
  }

  void cancel() {
    if (busy) return;
    _action.value = null;
    _issue.value = null;
    address.clear();
  }

  Future<void> submit(String language) async {
    if (!manage || linked || busy || action == null) return;
    final invitation = pending;
    _busy.value = true;
    _issue.value = null;
    try {
      if (action == InvitationAction.revoke) {
        if (invitation == null) return;
        await work.client.revokeAccountInvitation({
          'invitationId': invitation['id'],
        });
      } else {
        final value = address.text.trim();
        final phone = method != 'email';
        if (!methods.contains(method) ||
            value.isEmpty && !keep ||
            !phone &&
                value.isNotEmpty &&
                !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
          _issue.value = InvitationIssue.invalid;
          return;
        }
        if (phone && value.isNotEmpty) {
          final available = await _options(value);
          if (!manage) return;
          if (!available.contains(method)) {
            _issue.value = InvitationIssue.unavailable;
            return;
          }
        }
        final body = {
          'locale': language,
          'contactChannel': phone ? 'phone' : 'email',
          if (phone) 'phoneMethod': method,
          if (value.isNotEmpty) 'contactValue': value,
        };
        if (invitation == null) {
          await work.client.sendAccountInvitation({
            ...body,
            'kind': kind,
            'targetId': id,
          });
        } else {
          await work.client.resendAccountInvitation({
            ...body,
            'invitationId': invitation['id'],
          });
        }
      }
      if (!manage) return;
      _action.value = null;
      address.clear();
      await refresh();
    } catch (_) {
      if (manage) _issue.value = InvitationIssue.failed;
    } finally {
      if (current) _busy.value = false;
    }
  }
}
