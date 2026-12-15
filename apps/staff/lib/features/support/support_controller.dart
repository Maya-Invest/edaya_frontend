import 'dart:async';
import 'dart:math';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

const _limit = 25;
const _root = '/core/school-administration/support/';
typedef SupportQuery = ({String? school, int offset});
typedef SupportData = ({
  SchoolClient client,
  Membership member,
  bool owner,
  bool active,
  List<Json> cases,
  List<Json> grants,
});

enum SupportAction { create, reply, approve, revoke }

enum SupportFailure { invalid, changed, denied, unavailable }

/// Minimal support is available even when normal admission is suspended.
/// Bind every call to its verified staff profile, never to a platform actor.
class SupportController extends LevitController
    with LevitTasksMixin, LevitTimeMixin {
  SupportController(this.session, this.router, {this.workspace})
    : _account = session.account;
  final Workspace? workspace;
  final StaffSession session;
  final StaffRouter router;
  final Object? _account;

  bool get signedIn => _account != null;
  bool get current =>
      !isClosed &&
      !isClosing &&
      identical(_account, session.account) &&
      (workspace == null
          ? router.showSupport
          : session.work == workspace &&
                workspace!.can('WORKSPACE_ACCESS') &&
                workspace!.can('ACCESS_CONTROL_MANAGE') &&
                router.address.path == '/school/administration' &&
                router.address.queryParameters['tab'] == 'support');
  final _members = LxVar<List<Membership>>([], isSensitive: true);
  List<Membership> get members => _members.value;
  final _state = LxVar<LxStatus<SupportData?>>(LxWaiting(), isSensitive: true);
  LxStatus<SupportData?> get state => _state.value;
  SupportData? get data => switch (state) {
    LxSuccess<SupportData?>(:final value) => value,
    _ => null,
  };
  late final _query = lxComputed(() {
    final params = router.address.queryParameters;
    return (
      school: workspace?.schoolId ?? params['schoolId'],
      offset: max(0, int.tryParse(params['offset'] ?? '') ?? 0),
    );
  }, isSensitive: true);
  SupportQuery get query => _query.value;
  Membership? get member =>
      members.where((m) => m.school == query.school).firstOrNull ??
      members.firstOrNull;
  bool get hasNext =>
      (data?.cases.length ?? 0) >= _limit ||
      (data?.grants.length ?? 0) >= _limit;
  bool get hasPrevious => query.offset > 0;
  String? get caseId => router.address.queryParameters['case'];
  Json? get detail => data?.cases.where((c) => c['id'] == caseId).firstOrNull;
  List<Json> visibleReplies(Json item) =>
      rows(item['replies']).where((r) => r['internal'] == false).toList();

  @override
  void onInit() {
    super.onInit();
    if (!signedIn) return;
    LxWorker.onChangeDistinct(_query, (_) => unawaited(refresh()));
    unawaited(refresh());
  }

  void signIn() => router.open(Uri(path: '/login'));
  void security() => router.open(
    Uri(path: '/account/security', queryParameters: {'return': 'support'}),
  );
  void home() => router.open(Uri(path: '/dashboard'));
  bool get hasWorkspace => session.work != null;

  void _open(String school, int offset, [String? id]) {
    if (!current) return;
    if (workspace != null) {
      if (school != workspace!.schoolId) return;
      final query = Map<String, dynamic>.of(router.address.queryParametersAll)
        ..removeWhere(
          (key, _) => const {'schoolId', 'case', 'offset'}.contains(key),
        );
      if (offset > 0) query['offset'] = '$offset';
      if (id != null) query['case'] = id;
      router.open(router.address.replace(queryParameters: query));
      return;
    }
    router.open(
      Uri(
        path: '/support',
        queryParameters: {
          'schoolId': school,
          if (offset > 0) 'offset': '$offset',
          'case': ?id,
        },
      ),
    );
  }

  void chooseSchool(Membership? next) {
    if (next != null && members.contains(next)) _open(next.school, 0);
  }

  void previous() {
    if (hasPrevious && member != null) {
      _open(member!.school, max(0, query.offset - _limit));
    }
  }

  void next() {
    if (hasNext && member != null) _open(member!.school, query.offset + _limit);
  }

  void showCase(Json row) {
    if (data?.cases.contains(row) == true) {
      _open(member!.school, query.offset, row['id']);
    }
  }

  void closeCase() {
    if (member != null) _open(member!.school, query.offset);
  }

  Future<void> edit(
    SupportAction action,
    Json? target,
    Future<bool?> Function() present,
  ) async {
    if (!allows(action, target)) return;
    final release = router.guardExit((_) async => false);
    try {
      if (await present() == true && current) await refresh();
    } finally {
      release();
    }
  }

  Future<void> refresh() async {
    if (!current || !signedIn) return;
    final route = query;
    _state.value = LxWaiting();
    cancelTimer('grant-expiry');
    await runLatestOrNull<void>('support', (task) async {
      bool stale() => task.isCancelled || !current || query != route;
      try {
        if (workspace case final school?) {
          _members.value = [school.member];
        } else {
          final profiles = await session.client().authorizationProfiles();
          if (stale()) return;
          _members.value = profiles
              .where((p) => p['kind'] == 'staff')
              .map(Membership.new)
              .toList();
        }
        final selected = member;
        if (selected == null) {
          _state.value = const LxSuccess(null);
          return;
        }
        final client = workspace?.client ?? session.client(selected);
        final context = await client.requestRoute<Json>(
          'POST',
          '${_root}context',
          body: <String, dynamic>{},
        );
        if (stale()) return;
        if (context['schoolId'] != selected.school) throw ApiError(403, null);
        Future<List<Json>> read(String endpoint) async {
          final res = await client.requestRoute<Json>(
            'POST',
            '$_root$endpoint',
            body: {'limit': _limit, 'offset': route.offset},
          );
          final items = rows(res['items']);
          if (items.any((row) => row['schoolId'] != selected.school)) {
            throw ApiError(403, null);
          }
          return items;
        }

        final lists = await Future.wait([read('list'), read('grants')]);
        if (stale()) return;
        _state.value = LxSuccess((
          member: selected,
          client: client,
          owner: context['isOwner'] == true,
          active: context['active'] == true,
          cases: lists.first,
          grants: lists.last,
        ));
        _watchExpiry();
      } catch (error, trace) {
        if (!stale()) _state.value = LxError(error, trace);
      }
    }, metadata: privateTask);
  }

  final _clock = LxVar(DateTime.now());
  void _watchExpiry() {
    final now = DateTime.now();
    _clock.value = now;
    final deadlines =
        data!.grants
            .map((g) => DateTime.parse(g['expiresAt']))
            .where((d) => d.isAfter(now))
            .toList()
          ..sort();
    if (deadlines.isNotEmpty) {
      debounce('grant-expiry', deadlines.first.difference(now), () {
        if (current && data != null) _watchExpiry();
      });
    }
  }

  bool expired(Json grant) =>
      !DateTime.parse(grant['expiresAt']).isAfter(_clock.value);
  bool allows(SupportAction action, Json? target) {
    final page = data;
    if (!current || page == null || page.member != member) return false;
    if (action == SupportAction.create) return target == null;
    if (target == null || target['schoolId'] != page.member.school) {
      return false;
    }
    if (action == SupportAction.reply) return page.cases.contains(target);
    if (!page.owner ||
        !page.grants.contains(target) ||
        target['status'] == 'revoked') {
      return false;
    }
    if (action == SupportAction.revoke) return true;
    final actions = (target['actions'] as List).cast<String>();
    return page.active &&
        target['status'] == 'requested' &&
        actions.isNotEmpty &&
        actions.every(
          const {
            'school.summary',
            'school.structure',
            'school.onboarding',
          }.contains,
        ) &&
        !expired(target) &&
        DateTime.parse(target['expiresAt']).isAfter(DateTime.now());
  }
}

/// Each editor is tied to the exact displayed response, including its revision.
class SupportEditorController extends LevitController with LevitTasksMixin {
  SupportEditorController(this.parent, this.action, this.target)
    : _page = parent.data!,
      _address = parent.router.address;
  final SupportController parent;
  final SupportAction action;
  final Json? target;
  final SupportData _page;
  final Uri _address;
  final _subject = LxVar('', isSensitive: true);
  final _text = LxVar('', isSensitive: true);
  final _busy = LxVar(false);
  final _failure = LxVar<SupportFailure?>(null);
  bool get busy => _busy.value;
  SupportFailure? get failure => _failure.value;
  bool get validTarget =>
      !isClosed &&
      parent.current &&
      parent.router.address == _address &&
      parent.data == _page &&
      parent.allows(action, target);
  void changeSubject(String v) => _subject.value = v;
  void changeText(String v) => _text.value = v;
  bool get creating => action == SupportAction.create;
  bool get writing => creating || action == SupportAction.reply;
  (String, String)? _last;
  String? _requestId;
  String get _endpoint => switch (action) {
    SupportAction.create => 'create',
    SupportAction.reply => 'reply',
    _ => 'decide-access',
  };

  Future<bool> save() async {
    if (busy) return false;
    if (!validTarget) {
      _failure.value = SupportFailure.changed;
      return false;
    }
    final subject = _subject.value.trim(), text = _text.value.trim();
    if ((creating && (subject.length < 3 || subject.length > 200)) ||
        (writing && (text.length < (creating ? 3 : 1) || text.length > 5000))) {
      _failure.value = SupportFailure.invalid;
      return false;
    }
    // Preserve the same request identity for an unchanged, uncertain retry.
    if (_last != (subject, text)) {
      final random = Random.secure();
      _requestId = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      _last = (subject, text);
    }
    final body = <String, dynamic>{
      'requestId': _requestId,
      if (creating) ...{
        'subject': subject,
        'description': text,
      } else ...{
        'id': target!['id'],
        'revision': target!['revision'],
        if (writing) 'text': text else 'decision': action.name,
      },
    };
    _busy.value = true;
    _failure.value = null;
    return runJoin<bool>('save', (task) async {
      try {
        final result = await _page.client.requestRoute<Json>(
          'POST',
          '$_root$_endpoint',
          body: body,
        );
        if (isClosed || task.isCancelled || !parent.current) return false;
        if (result['schoolId'] != _page.member.school ||
            (!creating && result['id'] != target!['id'])) {
          throw ApiError(409, null);
        }
        return true;
      } catch (error) {
        if (!isClosed && !task.isCancelled) {
          _failure.value = switch (error) {
            ApiError(status: 401 || 403) => SupportFailure.denied,
            ApiError(status: 409) => SupportFailure.changed,
            _ => SupportFailure.unavailable,
          };
        }
        return false;
      } finally {
        if (!isClosed) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}
