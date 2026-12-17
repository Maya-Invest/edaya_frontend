import 'package:levit_flutter/utilities.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:levit_flutter/levit_flutter.dart';
import '../auth/app_session_controller.dart';
import '../../access/school_client.dart';
import 'messaging_events.dart';

String messagingRequestId() => List.generate(
  16,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

class ConversationController extends LevitController with LevitTimeMixin {
  ConversationController({
    required this.session,
    required this.client,
    this.conversationId,
    this.visible = true,
  });
  final AppSessionController session;
  final SchoolClientFactory client;
  final String? conversationId;
  final _rows = LxVar<List<Map<String, dynamic>>>(const [], isSensitive: true);
  late final rows = _rows.asReadable;
  final _detail = LxVar<Map<String, dynamic>?>(null, isSensitive: true);
  late final detail = _detail.asReadable;
  final _error = LxVar('', isSensitive: true);
  late final error = _error.asReadable;
  final _busy = LxVar(false);
  late final busy = _busy.asReadable;
  final _sending = LxVar(false);
  late final sending = _sending.asReadable;
  final _unreadCount = LxVar(0);
  late final unreadCount = _unreadCount.asReadable;
  final _total = LxVar(0);
  late final total = _total.asReadable;
  final _hasMoreRows = LxVar(false);
  late final hasMoreRows = _hasMoreRows.asReadable;
  int _nextOffset = 0;
  final _identity = LxVar('', isSensitive: true);
  late final identity = _identity.asReadable;
  bool visible;
  bool foreground = true;
  bool _closed = false;
  int _generation = 0;
  String? _retryDigest;
  String? _retryId;
  String get sessionKey {
    final grants = session.grants.value;
    return '${session.user.value?.id}|${grants?.schoolId}|${grants?.kind}|${grants?.actorId}';
  }

  @override
  void onInit() {
    super.onInit();

    _identity.value = sessionKey;
    void changed() {
      if (identity.value != sessionKey) {
        _generation++;
        Levit.batch(() {
          _busy.value = false;
          _sending.value = false;
          _rows.value = const [];
          _detail.value = null;
          _unreadCount.value = 0;
          _total.value = 0;
          _hasMoreRows.value = false;
          _nextOffset = 0;
          _error.value = '';
          _identity.value = sessionKey;
        });
        _retryDigest = null;
        _retryId = null;
        if (visible && foreground) unawaited(refresh());
      }
    }

    own(session.grants.stream.listen((_) => changed()));
    own(session.user.stream.listen((_) => changed()));
    own(
      messagingRefreshEvents.stream.listen((_) {
        if (visible && foreground) unawaited(refresh());
      }),
    );
    startInterval('timer', const Duration(seconds: 15), (_) {
      if (visible && foreground) unawaited(refresh());
    });
    if (visible && foreground) unawaited(refresh());
  }

  void setActivity({required bool visible, required bool foreground}) {
    final wasActive = this.visible && this.foreground;
    this.visible = visible;
    this.foreground = foreground;
    if (!wasActive && visible && foreground) {
      scheduleMicrotask(() {
        if (!_closed && this.visible && this.foreground) unawaited(refresh());
      });
    }
  }

  @override
  Future<void> onClose() async {
    _closed = true;
    _generation++;
    cancelTimer('timer');
    await super.onClose();
  }

  Future<void> refresh({bool more = false}) async {
    if (_closed || session.grants.value == null || busy.value) {
      return;
    }
    final key = sessionKey;
    final generation = ++_generation;
    _busy.value = true;
    try {
      final id = conversationId;
      if (id == null) {
        await _loadList(more, key, generation);
      } else {
        final existingMessages = detail.value?['messages'] as List?;
        final before =
            more && existingMessages != null && existingMessages.isNotEmpty
            ? (existingMessages.first as Map)['sequence']
            : null;
        final captured = client();
        final response = await captured.runQuery('get-conversation', {
          'conversationId': id,
          'beforeSequence': ?before,
          'limit': 50,
        });
        if (_closed || key != sessionKey || generation != _generation) return;
        if (more) {
          response['messages'] = [
            ...response['messages'] as List,
            ...?detail.value?['messages'] as List?,
          ];
        }
        if (!more && existingMessages != null && existingMessages.isNotEmpty) {
          final fresh = response['messages'] as List;
          if (fresh.isNotEmpty) {
            final firstSequence = (fresh.first as Map)['sequence'] as num;
            final retained = existingMessages
                .where((m) => (m['sequence'] as num) < firstSequence)
                .toList();
            if (retained.isNotEmpty) {
              response['messages'] = [...retained, ...fresh];
              response['hasMore'] = detail.value?['hasMore'] ?? false;
            }
          }
        }
        _detail.value = response;
        final messages = response['messages'] as List;
        if (!more &&
            visible &&
            foreground &&
            messages.isNotEmpty &&
            (response['conversation'] as Map)['unread'] == true) {
          await captured.runCommand('mark-conversation-read', {
            'conversationId': id,
            'throughSequence': (messages.last as Map)['sequence'],
          });
          if (!_closed && key == sessionKey && generation == _generation) {
            conversationCountsChanged.add(null);
          }
        }
      }
      if (!_closed && key == sessionKey && generation == _generation)
        _error.value = '';
    } catch (e) {
      if (!_closed && key == sessionKey && generation == _generation) {
        _error.value = e.toString();
        // Do not retain content after the server revokes access.
        if (e is api.ApiError && (e.status == 403 || e.status == 404)) {
          _rows.value = const [];
          _detail.value = null;
          _unreadCount.value = 0;
          _total.value = 0;
          _hasMoreRows.value = false;
          _nextOffset = 0;
        }
      }
    } finally {
      if (!_closed && generation == _generation) _busy.value = false;
    }
  }

  Future<void> _loadList(bool more, String key, int generation) async {
    final items = <String, Map<String, dynamic>>{
      if (more)
        for (final row in rows.value) row['id'] as String: row,
    };
    var offset = more ? _nextOffset : 0;
    final target = more ? offset + 25 : max(25, _nextOffset);
    late int found, unread;
    late bool hasMore;
    do {
      final response = await client().runQuery('list-conversations', {
        'offset': offset,
        'limit': min(100, target - offset),
      });
      if (_closed || key != sessionKey || generation != _generation) return;
      final page = (response['items'] as List).cast<Map>();
      for (final row in page) {
        items[row['id'] as String] = Map<String, dynamic>.from(row);
      }
      offset += page.length;
      found = (response['total'] as num).toInt();
      unread = (response['unreadCount'] as num).toInt();
      hasMore = page.isNotEmpty && offset < found;
    } while (hasMore && offset < target);
    _nextOffset = offset;
    _rows.value = items.values.toList();
    _total.value = found;
    _unreadCount.value = unread;
    _hasMoreRows.value = hasMore;
  }

  Future<Map<String, dynamic>> recipients(String? studentId) => client()
      .runQuery('list-conversation-recipients', {'studentId': ?studentId});
  Future<String?> send(Map<String, dynamic> input, {bool start = false}) async {
    if (_closed || sending.value) return null;
    final key = sessionKey;
    final digest = jsonEncode(input);
    if (_retryDigest != digest) {
      _retryDigest = digest;
      _retryId = messagingRequestId();
    }
    _sending.value = true;
    _error.value = '';
    try {
      final response = await client().runCommand(
        start ? 'start-conversation' : 'reply-conversation',
        {...input, 'requestId': _retryId},
      );
      if (_closed || key != sessionKey) return null;
      _retryDigest = null;
      _retryId = null;
      conversationCountsChanged.add(null);
      await refresh();
      if (_closed || key != sessionKey) return null;
      return response['id'] as String;
    } catch (e) {
      if (!_closed && key == sessionKey) {
        if (e is api.ApiError &&
            jsonEncode(e.body).contains('CONVERSATION_CHANGED')) {
          await refresh();
          if (!_closed && key == sessionKey)
            _error.value = 'CONVERSATION_CHANGED';
        } else {
          _error.value = 'SEND_FAILED';
        }
      }
      return null;
    } finally {
      if (!_closed && key == sessionKey) _sending.value = false;
    }
  }
}
