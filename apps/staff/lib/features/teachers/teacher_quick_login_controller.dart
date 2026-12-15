import 'dart:async';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'teacher_profile_controller.dart';

class TeacherQuickLoginController extends ReadController<Json>
    with LevitTimeMixin {
  TeacherQuickLoginController(this.profile)
    : super(profile.session, profile.work);
  final TeacherProfileController profile;
  final _busy = LxVar(false), _open = LxVar(false), _canReveal = LxVar(false);
  final _identifier = LxVar('', isSensitive: true), _expiry = LxVar('week');
  final _notice = LxVar(''), _code = LxVar('', isSensitive: true);
  String? _request;
  int _generation = 0;
  bool get busy => _busy.value;
  bool get open => _open.value;
  String get notice => _notice.value;
  String get identifier => _identifier.value;
  String get expiry => _expiry.value;
  String get code => _code.value;
  List<Json> get contacts => rows(data?['contacts'] ?? []);
  Json? get active => data?['active'];
  Json get expiries => data?['expiries'] ?? {};
  static const periods = ['week', 'month', 'period', 'year', 'none'];
  String get path =>
      '/core/teachers/${Uri.encodeComponent(profile.id)}/quick-login-code';
  @override
  bool get canLoad => current && profile.quickLogin && profile.tab == 'profile';
  bool get canIssue =>
      canLoad &&
      !busy &&
      open &&
      contacts.any((c) => c['id'] == identifier) &&
      periods.contains(expiry) &&
      expiries.containsKey(expiry);
  bool get _local =>
      kDebugMode &&
      const {
        '127.0.0.1',
        'localhost',
      }.contains(Uri.parse(session.auth.baseUrl).host);
  bool get canReveal => _local && canLoad && _canReveal.value && active != null;
  @override
  void onInit() {
    super.onInit();
    if (_local) {
      final listener = AppLifecycleListener(
        onHide: clear,
        onInactive: clear,
        onPause: clear,
      );
      own(listener.dispose);
      own(clear);
    }
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final options = await work.client.requestRoute<Json>('GET', path);
    task.throwIfCancelled();
    if (!canLoad) return options;
    final list = rows(options['contacts']);
    if (!list.any((c) => c['id'] == identifier)) {
      _identifier.value = list.firstOrNull?['id'] ?? '';
    }
    if (_local && options['active'] != null) {
      try {
        final capabilities = await work.client.requestRoute<Json>(
          'GET',
          '/edaya/testing/capabilities',
        );
        if (!task.isCancelled && canLoad) {
          _canReveal.value = capabilities['teacherQuickCodeReveal'] == true;
        }
      } catch (_) {
        /* Developer-only affordance remains unavailable. */
      }
    }
    return options;
  }

  void clear() {
    _generation++;
    cancelTimer('hide-code');
    if (!isClosed) _code.value = '';
  }

  void toggle() {
    if (!canLoad || busy) return;
    clear();
    _open.value = !open;
    _notice.value = '';
  }

  void choose(String? value) {
    if (busy ||
        value == null ||
        !contacts.any((c) => c['id'] == value) ||
        identifier == value) {
      return;
    }
    _identifier.value = value;
    _request = null;
  }

  void period(String? value) {
    if (busy ||
        value == null ||
        !expiries.containsKey(value) ||
        value == expiry) {
      return;
    }
    _expiry.value = value;
    _request = null;
  }

  Future<void> issue() async {
    if (!canIssue) return;
    clear();
    _busy.value = true;
    try {
      final res = await work.client.requestRoute<Json>(
        'POST',
        path,
        body: {
          'requestId': _request ??= newUuid(),
          'identifierId': identifier,
          'expiry': expiry,
        },
      );
      if (!canLoad) return;
      _notice.value = res['status'] ?? 'unconfirmed';
      _request = null;
      _open.value = false;
      await refresh();
    } catch (_) {
      if (canLoad) _notice.value = 'unavailable';
    } finally {
      if (canLoad) _busy.value = false;
    }
  }

  Future<void> reveal() async {
    if (!canReveal || busy) return;
    clear();
    final generation = _generation;
    _busy.value = true;
    try {
      final res = await work.client.requestRoute<Json>(
        'POST',
        '/core/dev/teachers/${Uri.encodeComponent(profile.id)}/quick-login-code/reveal',
        body: {},
      );
      if (!canReveal ||
          generation != _generation ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final end = (active?['expiry'] as num?)?.toInt();
      final remaining = end == null
          ? 60000
          : end - DateTime.now().millisecondsSinceEpoch;
      if (remaining <= 0) return;
      _code.value = res['code'];
      debounce(
        'hide-code',
        Duration(milliseconds: remaining.clamp(0, 60000)),
        clear,
      );
    } catch (_) {
      if (canLoad) _notice.value = 'unavailable';
    } finally {
      if (canLoad) _busy.value = false;
    }
  }
}
