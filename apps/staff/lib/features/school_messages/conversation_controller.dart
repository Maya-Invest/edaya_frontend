import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'school_messages_controller.dart';

typedef Thread = ({Json conversation, List<Json> messages, bool more});

enum ConversationIssue { read, older, save, review, forbidden }

class ConversationController extends ReadController<Thread> {
  ConversationController(this.page, this.id, this.confirm)
    : super(page.session, page.work);
  final SchoolMessagesController page;
  final String id;
  final Future<bool> Function(BuildContext) confirm;
  @override
  bool get canLoad => page.active && page.selected == id;
  bool get active => current && canLoad;
  late final draft = own(TextEditingController());
  late final scroll = own(ScrollController());
  final _text = LxVar('', isSensitive: true);
  final _issue = LxVar<ConversationIssue?>(null);
  final _sending = LxVar(false), _loading = LxVar(false);
  bool get sending => _sending.value;
  bool get loading => _loading.value;
  ConversationIssue? get issue => _issue.value;
  bool get reply => page.uri.queryParameters['modal'] == 'reply';
  bool get canReply => _allowed('reply');
  bool get canResolve =>
      _allowed('resolve') && data?.conversation['status'] != 'resolved';
  bool _allowed(String action) =>
      active &&
      page.has('SCHOOL_MESSAGES_REPLY') &&
      data?.conversation['destination'] == 'school' &&
      data?.conversation['allowedActions'][action] == true;
  bool get canSend =>
      reply &&
      canReply &&
      !sending &&
      issue != ConversationIssue.review &&
      _text.value.trim().isNotEmpty &&
      _text.value.length <= 10000;
  String? _signature;
  String _request = newUuid();
  int? _version;
  int _generation = 0;
  Thread? _last;
  @override
  void onInit() {
    super.onInit();
    own(
      page.shell.router.guardExit((next) async {
        if (!active) return true;
        if (sending) return false;
        if (next.path == page.uri.path || _text.value.trim().isEmpty) {
          return true;
        }
        final ctx = page
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return ctx != null && await confirm(ctx) && active && !sending;
      }),
    );
  }

  void change(String value) => _text.value = value;
  void begin() {
    if (!canReply || sending) return;
    _version = data!.conversation['version'];
    _issue.value = null;
    page.navigate(id, reply: true);
  }

  void closeReply() {
    if (!active || sending) return;
    _version = null;
    _issue.value = null;
    page.navigate(id);
  }

  void back() {
    if (active && !sending) page.navigate(null);
  }

  Future<Thread> _get([int? before]) async {
    final response = await work.client.getConversation({
      'conversationId': id,
      'limit': 50,
      'beforeSequence': ?before,
    });
    final Json row = response['conversation'];
    page.verify(row);
    if (row['id'] != id) throw ApiError(403, null);
    final messages = rows(response['messages']);
    if (messages.any(
      (m) => m['schoolId'] != work.schoolId || m['conversationId'] != id,
    )) {
      throw ApiError(403, null);
    }
    return (
      conversation: row,
      messages: messages,
      more: response['hasMore'] == true,
    );
  }

  Thread _merge(Thread previous, Thread latest) {
    final bySequence = <int, Json>{
      for (final row in [...previous.messages, ...latest.messages])
        row['sequence'] as int: row,
    };
    final order = bySequence.keys.toList()..sort();
    return (
      conversation: latest.conversation,
      messages: [for (final key in order) bySequence[key]!],
      more: previous.more,
    );
  }

  @override
  Future<Thread> read(LevitTaskContext task) async {
    final generation = ++_generation;
    _loading.value = false;
    _issue.value = null;
    final next = await _get();
    task.throwIfCancelled();
    if (!active || generation != _generation) return next;
    final row = next.conversation;
    if (reply) _version ??= row['version'];
    if (row['unread'] == true && next.messages.isNotEmpty) {
      final through = next.messages.last['sequence'];
      try {
        await work.client.markConversationRead({
          'conversationId': id,
          'throughSequence': through,
        });
        if (active && generation == _generation) page.reconcile();
      } on ApiError catch (e) {
        if (e.status == 401 || e.status == 403 || e.status == 404) rethrow;
        if (active && generation == _generation) {
          _issue.value = ConversationIssue.read;
        }
      } catch (_) {
        if (active && generation == _generation) {
          _issue.value = ConversationIssue.read;
        }
      }
    }
    if (!active || generation != _generation) return next;
    final previous = _last;
    final keep =
        previous != null &&
        next.more &&
        previous.messages.isNotEmpty &&
        next.messages.isNotEmpty &&
        (previous.messages.last['sequence'] as int) >=
            (next.messages.first['sequence'] as int) - 1;
    return _last = keep ? _merge(previous, next) : next;
  }

  Future<void> older() async {
    final previous = data;
    if (!active ||
        previous == null ||
        !previous.more ||
        previous.messages.isEmpty ||
        sending ||
        loading) {
      return;
    }
    final generation = _generation;
    _loading.value = true;
    await runJoin<void>('older', (task) async {
      bool valid() => active && !task.isCancelled && generation == _generation;
      try {
        final next = await _get(previous.messages.first['sequence']);
        if (!valid()) return;
        final result = _merge(next, previous);
        _last = result;
        publish(result);
        if (issue == ConversationIssue.older) _issue.value = null;
      } catch (e) {
        if (!valid()) return;
        if (e is ApiError && const [401, 403, 404].contains(e.status)) {
          _last = null;
          await refresh();
        } else {
          _issue.value = ConversationIssue.older;
        }
      } finally {
        if (valid()) _loading.value = false;
      }
    }, metadata: privateTask);
  }

  Future<void> send() => _write(true);
  Future<void> resolve() => _write(false);
  Future<void> _write(bool message) async {
    if (!active ||
        sending ||
        loading ||
        data == null ||
        (message ? !canSend : !canResolve)) {
      return;
    }
    final input = <String, dynamic>{
      'conversationId': id,
      'expectedVersion': message
          ? (_version ?? data!.conversation['version'])
          : data!.conversation['version'],
      if (message) 'body': _text.value.trim(),
    };
    final signature = jsonEncode(input);
    if (_signature != signature) {
      _request = newUuid();
      _signature = signature;
    }
    input['requestId'] = _request;
    _sending.value = true;
    _issue.value = null;
    await runJoin<void>('send', (task) async {
      bool valid() => active && !task.isCancelled;
      try {
        if (message) {
          await work.client.replyConversation(input);
        } else {
          await work.client.resolveConversation(input);
        }
        if (!valid()) return;
        _version = null;
        _signature = null;
        _text.value = '';
        draft.clear();
        _sending.value = false;
        if (reply) page.navigate(id);
        page.reconcile();
        await refresh();
      } catch (e) {
        if (!valid()) return;
        if (e is ApiError && e.status == 409) {
          await refresh();
          if (valid()) _issue.value = ConversationIssue.review;
        } else if (e is ApiError && const [401, 403, 404].contains(e.status)) {
          _last = null;
          await refresh();
          if (valid()) _issue.value = ConversationIssue.forbidden;
        } else {
          _issue.value = ConversationIssue.save;
        }
      } finally {
        if (!isClosed) _sending.value = false;
      }
    }, metadata: privateTask);
  }
}
