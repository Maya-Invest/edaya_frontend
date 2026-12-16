import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

enum SecurityStep { methods, link, enroll, verify }

enum SecurityError { load, changed, saved, mutation }

class SignInMethod {
  SignInMethod(Map<String, dynamic> data)
    : id = data['id'] as String,
      value = data['value'] as String,
      phone = data['kind'] == 'phone',
      primary = data['messagingPrimary'] == true,
      recovery = data['recoveryEligible'] == true;
  final String id, value;
  final bool phone, primary, recovery;
}

typedef AccountAccess = ({List<SignInMethod> methods, bool enrolled});

/// Account-level route. A selected school, actor or academic year is optional.
class AccountSecurityController extends LevitController with LevitTasksMixin {
  AccountSecurityController(this._session, this._router, this._discard)
    : account = _session.account!;
  final Future<bool> Function(BuildContext) _discard;
  final StaffSession _session;
  final StaffRouter _router;
  final AuthUser account;
  bool get current => !isClosed && identical(_session.account, account);
  final _access = LxVar<LxStatus<AccountAccess>>(
    LxWaiting(),
    isSensitive: true,
  );
  AccountAccess? get access => switch (_access.value) {
    LxSuccess<AccountAccess>(:final value) => value,
    _ => null,
  };
  final _error = LxVar<SecurityError?>(null, isSensitive: true);
  SecurityError? get error => _error.value;
  final _step = LxVar(SecurityStep.methods, isSensitive: true);
  SecurityStep get step => _step.value;
  final _busy = LxVar(false);
  bool get busy => _busy.value;
  final _dirty = LxVar(false);
  bool get dirty => _dirty.value;
  void markDirty() => _dirty.value = true;
  SecurityStep _resume = SecurityStep.methods;
  String linkContact = '';
  bool recovery = false;
  Uri get _uri => _router.location.value.uri;
  bool get fromSupport => _uri.queryParameters['return'] == 'support';
  bool get canClose =>
      _uri.path != '/account/security' ||
      fromSupport ||
      _session.admission.value == Admission.onboarding ||
      _session.work != null;
  SignInMethod? get removal => access?.methods
      .where((item) => item.id == _uri.queryParameters['unlink'])
      .firstOrNull;
  bool get showSessionEmail =>
      error != SecurityError.changed &&
      account.email.isNotEmpty &&
      !(access?.methods.any(isCurrentMethod) ?? false);
  bool isCurrentMethod(SignInMethod method) =>
      !method.phone &&
      method.value.toLowerCase() == account.email.toLowerCase();
  bool canUnlink(SignInMethod method) =>
      access?.methods.contains(method) == true &&
      access!.methods.any((other) => other.id != method.id && other.recovery);
  bool canPromote(SignInMethod method) =>
      !method.primary &&
      access?.methods.contains(method) == true &&
      access!.methods.any(
        (other) => other.id != method.id && other.phone == method.phone,
      );

  @override
  void onInit() {
    super.onInit();
    own(_router.guardExit(_checkExit));
    // On direct entry admission can still be resolving school memberships.
    // Reuse its session response only during that same restore. A later open
    // must revalidate both the cookie and any newly linked contacts.
    final initial = _session.admission.value == Admission.loading
        ? _session.snapshot
        : null;
    unawaited(_read(initial: initial));
  }

  // Challenges are isolated from the host login and disposed with the editor.
  // The shared browser transport keeps the Rust account cookie.
  AuthClient newChallenge() => AuthClient(
    baseUrl: _session.auth.baseUrl,
    client: _session.auth.httpClient,
  );

  void accountChanged() {
    _access.value = LxWaiting();
    _reset();
    _error.value = SecurityError.changed;
  }

  Future<void> retry() =>
      error == SecurityError.changed ? _session.restore() : load();

  Future<void> load({bool saved = false}) => _read(saved: saved);

  Future<void> _read({bool saved = false, AuthSessionSnapshot? initial}) async {
    if (!current || busy) return;
    _busy.value = true;
    _error.value = null;
    _access.value = LxWaiting();
    try {
      await runLatestOrNull<void>('access', (task) async {
        bool stale() => task.isCancelled || !current;
        try {
          final (session, security) = await (
            initial == null
                ? _session.auth.getSession()
                : Future.value(
                    AuthResult<AuthSessionSnapshot?>.success(initial),
                  ),
            _session.auth.security(),
          ).wait;
          if (stale()) return;
          final snapshot = session.data;
          if (session.error != null) throw session.error!;
          if (snapshot == null) return requireVerification();
          if (snapshot.user.id != account.id ||
              snapshot.session.userId != account.id) {
            return accountChanged();
          }
          if (security.error != null) throw security.error!;
          _access.value = LxSuccess((
            methods: snapshot.identifiers
                .map(SignInMethod.new)
                .toList(growable: false),
            enrolled: security.data!.totpEnabled,
          ));
          if (step == SecurityStep.verify) {
            _step.value = _resume == SecurityStep.link
                ? SecurityStep.link
                : SecurityStep.methods;
            _resume = SecurityStep.methods;
          }
        } catch (e, stack) {
          if (stale()) return;
          if (e is AuthError && needsVerification(e)) {
            return requireVerification();
          }
          _error.value = saved ? SecurityError.saved : SecurityError.load;
          _access.value = LxError(e, stack);
        }
      }, metadata: privateTask);
    } finally {
      if (current) _busy.value = false;
    }
  }

  bool needsVerification(AuthError e) => const {
    'reauthentication_required',
    'unauthorized',
    'session_expired',
    'not_authenticated',
  }.contains(e.code);
  void requireVerification() {
    if (step != SecurityStep.verify) _resume = step;
    _error.value = null;
    _step.value = SecurityStep.verify;
    _dirty.value = true;
  }

  Future<void> reauthenticated() async {
    if (!current) return;
    _session.auth.clearCredentials();
    _dirty.value = linkContact.isNotEmpty || recovery;
    await load();
  }

  void link() {
    if (!current || busy || access == null || removal != null) return;
    _error.value = null;
    _step.value = SecurityStep.link;
  }

  void enroll() {
    if (!current || busy || access?.enrolled != false || removal != null) {
      return;
    }
    _error.value = null;
    _step.value = SecurityStep.enroll;
  }

  void _reset() {
    _dirty.value = false;
    linkContact = '';
    recovery = false;
    _resume = SecurityStep.methods;
    _step.value = SecurityStep.methods;
    _error.value = null;
  }

  Future<void> completed() async {
    if (!current) return;
    _reset();
    await load(saved: true);
  }

  void _changeRemoval(String? id) {
    final query = Map.of(_uri.queryParameters);
    if (id == null) {
      query.remove('unlink');
    } else {
      query['unlink'] = id;
    }
    final uri = _uri.replace(queryParameters: query);
    final from = _router.location.value.origin;
    _router.open(uri, from: from == null ? null : Uri.tryParse(from));
  }

  void requestRemoval(SignInMethod method) {
    if (current && !busy && step == SecurityStep.methods && canUnlink(method)) {
      _error.value = null;
      _changeRemoval(method.id);
    }
  }

  Future<void> promote(SignInMethod method) =>
      canPromote(method) && removal == null
      ? _write(method, unlink: false)
      : Future.value();
  Future<void> unlink() {
    final target = removal;
    if (target == null || !canUnlink(target)) return Future.value();
    return _write(target, unlink: true);
  }

  Future<void> _write(SignInMethod method, {required bool unlink}) async {
    if (!current || busy || step != SecurityStep.methods) return;
    _busy.value = true;
    _error.value = null;
    bool success = false;
    try {
      await runJoin<void>('change', (task) async {
        try {
          final result = unlink
              ? await _session.auth.unlinkIdentifier(method.id)
              : await _session.auth.selectMessagingPrimary(method.id);
          if (!current || task.isCancelled) return;
          if (result.error != null) throw result.error!;
          success = true;
        } catch (e) {
          if (!current || task.isCancelled) return;
          if (e is AuthError && needsVerification(e)) {
            return requireVerification();
          }
          _error.value = SecurityError.mutation;
        }
      }, metadata: privateTask);
    } finally {
      if (current) _busy.value = false;
    }
    if (!success || !current) return;
    if (unlink) {
      final restore = _session.restore();
      _router.replace('/login');
      await restore;
    } else {
      await load(saved: true);
    }
  }

  Future<bool>? _asking;
  Future<bool> _checkExit(Uri next) async {
    if (!current || next == _uri || !dirty) return true;
    final context = _router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    if (context == null) return false;
    return _allowDiscard(context);
  }

  Future<bool> _allowDiscard(BuildContext context) async {
    if (!dirty) return true;
    final choice = _asking ??= _discard(context);
    try {
      if (!await choice || !current) return false;
      _dirty.value = false;
      return true;
    } finally {
      _asking = null;
    }
  }

  Future<void> guarded(BuildContext context, void Function() action) async {
    if (busy || !current || !await _allowDiscard(context)) return;
    if (current && !busy) action();
  }

  void cancel() {
    if (!current || busy) return;
    _reset();
    if (_uri.queryParameters.containsKey('unlink')) _changeRemoval(null);
    if (access == null) unawaited(_session.restore());
  }

  void close() {
    if (!canClose || busy || !current) return;
    if (_uri.path == '/account/security') {
      if (_router.related != null) return _router.backToCaller();
      if (fromSupport) return _router.returnTo(Uri(path: '/support'));
      if (_session.admission.value == Admission.onboarding) {
        final query = _uri.queryParameters;
        final step = query['return'] == 'onboarding'
            ? int.tryParse(query['step'] ?? '')
            : null;
        // StaffRouter clamps the requested step against this user's draft.
        _router.open(
          Uri(
            path: '/onboarding',
            queryParameters: step == null ? null : {'step': '$step'},
          ),
        );
        return;
      }
      _router.open(
        Uri(
          path: '/dashboard',
          queryParameters: _uri.queryParameters['return'] == 'profile'
              ? {'modal': 'account-profile', 'modalTab': 'profile'}
              : null,
        ),
      );
      return;
    }
    final q = Map.of(_uri.queryParameters)
      ..remove('modal')
      ..remove('modalTab')
      ..remove('unlink');
    final from = _router.location.value.origin;
    _router.open(
      _uri.replace(queryParameters: q),
      from: from == null ? null : Uri.tryParse(from),
    );
  }

  void support() => _router.openRelated(Uri(path: '/support'));
  void signOut() {
    if (!current || busy) return;
    unawaited(_session.logout());
    _router.replace('/login');
  }
}
