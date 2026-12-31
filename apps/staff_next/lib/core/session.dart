import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart' show LoginSession;
import 'package:levit_flutter/levit_flutter.dart';

import 'clock.dart';
import '../features/onboarding/data/onboarding_draft.dart';
import '../features/onboarding/data/onboarding_service.dart';
import 'commands.dart';
import 'errors.dart';
import 'json.dart';
import 'rust_api.dart';
import 'storage.dart';
import 'uuid.dart';
import 'workspace.dart';

/// Tasks that touch people or money never reach diagnostics.
const privateTask = LevitTaskMeta(sensitive: true);

enum Admission { loading, anonymous, restricted, error, onboarding, ready, logoutFailed }

/// Who is signed in, which school and year they work in, and the only way to
/// read or change that school.
class Session extends LevitController with LevitTasksMixin implements LoginSession {
  Session(this.auth, {SchoolClient Function(Membership? member, String? year)? connect})
    : _connect = connect ?? ((member, year) => schoolClient(auth, member, year));

  final AuthClient auth;
  final SchoolClient Function(Membership? member, String? year) _connect;

  late final _admission = own(LxVar(Admission.loading));
  late final _snapshot = own(LxVar<AuthSessionSnapshot?>(null, isSensitive: true));
  late final _portal = own(LxVar<String?>(null));
  late final _work = own(LxVar<Workspace?>(null, isSensitive: true));
  late final _switchRejected = own(LxVar(false));

  LxReadable<Admission> get admission => _admission.asReadable;
  AuthSessionSnapshot? get snapshot => _snapshot();
  AuthUser? get account => snapshot?.user;

  /// Set when the account belongs to another EDAYA app.
  String? get portal => _portal();

  /// The open school and year. Every record read or changed belongs to it.
  Workspace? get work => _work();
  Workspace get desk => _work.value!;

  /// The person asked for a school or year they can no longer open.
  bool get switchRejected => _switchRejected();
  void dismissSwitchError() => _switchRejected.value = false;

  OnboardingDraft? _setup;
  OnboardingDraft? get setup => _setup;
  String? get onboardingInvitationId => _setup?.invitationId;

  String? _signingInAs;
  int _generation = 0;
  bool _leaving = false;

  SchoolClient client([Membership? member, String? year]) => _connect(member, year);

  // ---------------------------------------------------------------- reading

  final _topics = <String, LxVar<int>>{};

  LxVar<int> _topic(String name) => _topics.putIfAbsent(name, () => own(LxVar(0)));

  /// Subscribes the caller to [names]. A change that touches one of them makes
  /// every open view that watches it read again.
  int watch(Iterable<String> names) => names.fold(0, (sum, name) => sum + _topic(name)());

  int revision(Iterable<String> names) => names.fold(0, (sum, name) => sum + _topic(name).value);

  void touch(Iterable<String> names) => Levit.batch(() {
    for (final name in names) {
      _topic(name).value++;
    }
  });

  /// Makes every open view read again, after a change that may reach any list.
  void touchAll() => touch([..._topics.keys]);

  // --------------------------------------------------------------- changing

  /// Failed attempts at one change keep one request id, so sending it again
  /// after a lost answer can never apply it twice.
  final _requests = <String, String>{};

  /// Sends one command. [touches] names what it changes.
  Future<Json> run(String command, Json body, {Iterable<String> touches = const []}) =>
      _send(command, body, touches, desk.client.runCommand);

  /// The same for commands that answer with a list of records.
  Future<List<Json>> runAll(String command, Json body, {Iterable<String> touches = const []}) =>
      _send(command, body, touches, desk.client.runListCommand);

  Future<T> _send<T>(
    String command,
    Json body,
    Iterable<String> touches,
    Future<T> Function(String, Json) send,
  ) async {
    final origin = _work.value;
    if (!identifiedCommands.contains(command)) {
      final result = await send(command, body);
      if (identical(origin, _work.value)) touch(touches);
      return result;
    }
    final intent = jsonEncode([origin?.member.actor, origin?.yearId, command, body]);
    final id = _requests.putIfAbsent(intent, newUuid);
    try {
      final result = await send(command, {...body, 'requestId': id});
      _requests.remove(intent);
      if (identical(origin, _work.value)) touch(touches);
      return result;
    } on ApiError catch (error) {
      // The server decided against it, so the next attempt is a new request.
      if (error.status < 500 && error.status != 408 && error.status != 429) {
        _requests.remove(intent);
      }
      rethrow;
    }
  }

  final _steps = <String>{};

  /// Runs one step of a longer change. Sending the form again after a later
  /// step failed does not repeat it.
  Future<void> once(String step, Future<void> Function() change) async {
    if (_steps.contains(step)) return;
    await change();
    _steps.add(step);
  }

  final _times = <String, String>{};
  final _ids = <String, String>{};

  /// The identity of a record about to be created by [change]. Trying the same
  /// change again names the same record, so it can never be created twice.
  String idFor(String change) => _ids.putIfAbsent(change, newUuid);

  /// The moment a form was first sent. It stays the same when the form is sent
  /// again, so the server recognises the repeated change.
  String momentOf(String form) => _times.putIfAbsent(form, () => now().toUtc().toIso8601String());

  /// Reads the school, its years and its terms again after a page changed
  /// them. A year that disappeared needs a new admission.
  Future<void> refreshSchool() async {
    final work = _work.value;
    if (work == null) return;
    final catalog = await work.client.getAcademicContext({'schoolId': work.schoolId});
    if (!identical(work, _work.value)) return;
    final years = yearsFor(catalog, work.member);
    final active = years.where((y) => y['id'] == work.yearId).firstOrNull;
    if (active == null && (work.yearId != null || years.isNotEmpty)) {
      return restore(targetSchoolId: work.schoolId);
    }
    work.catalog.addAll(catalog);
    if (active != null) work.year?.addAll(active);
    touch(const ['school']);
  }

  // -------------------------------------------------------------- admission

  Future<void> startOnboarding(String invitationId) async {
    final user = account;
    if (isClosed || _leaving || user == null || invitationId.isEmpty) return;
    final existing = OnboardingDraft.load(user.id);
    _setup = existing.invitationId == invitationId && !existing.finished
        ? existing
        : (OnboardingDraft(user.id)..invitationId = invitationId);
    _setup!.save();
    Levit.batch(() {
      _work.value = null;
      _admission.value = Admission.onboarding;
    });
  }

  Future<void> retry() => admission.value == Admission.logoutFailed ? logout() : restore();

  /// Reads the account, its schools and its rights. [selected] keeps the
  /// current workspace when the wanted one has become unavailable.
  Future<void> restore({Membership? selected, String? yearId, String? targetSchoolId}) async {
    if (_leaving || isClosed) return;
    final ticket = ++_generation;
    final previous = selected == null ? null : _work.value;
    _setup = null;
    _requests.clear();
    Levit.batch(() {
      _snapshot.value = null;
      _portal.value = null;
      _work.value = null;
      _admission.value = Admission.loading;
    });
    await runLatestOrNull<void>('admit', (task) async {
      bool stale() => isClosed || task.isCancelled || ticket != _generation;
      try {
        if (edayaHttpUsesBrowserCredentials) auth.clearCredentials();
        final result = await auth.getSession();
        if (stale()) return;
        if (result.error != null) throw result.error!;
        final snapshot = result.data;
        final expected = previous?.account.id ?? _signingInAs;
        _signingInAs = null;
        if (snapshot == null ||
            snapshot.session.userId != snapshot.user.id ||
            (expected != null && snapshot.user.id != expected)) {
          auth.clearCredentials();
          _admission.value = Admission.anonymous;
          return;
        }
        _snapshot.value = snapshot;
        final account = snapshot.user;
        final draft = OnboardingDraft.load(account.id);
        void setUp() {
          _setup = draft;
          _admission.value = Admission.onboarding;
        }

        if (targetSchoolId == null &&
            selected == null &&
            (draft.pendingInvitation || draft.committed)) {
          return setUp();
        }
        final profiles = await client().authorizationProfiles();
        if (stale()) return;
        if (profiles.isEmpty && selected == null && targetSchoolId == null) {
          try {
            await client().effectiveGrants();
          } on ApiError catch (error) {
            if (stale()) return;
            if (error.status != 401 && error.status != 403) rethrow;
            return setUp();
          }
          if (stale()) return;
        }
        final members = profiles.where((m) => m['kind'] == 'staff').map(Membership.new).toList()
          ..sort((a, b) => a.actor.compareTo(b.actor));
        if (members.isEmpty) {
          _portal.value = profiles
              .map((entry) => entry['kind'])
              .whereType<String>()
              .where(const {'teacher', 'student', 'guardian'}.contains)
              .firstOrNull;
        }
        final saved = preference('school-v2-${auth.baseUrl}-${account.id}');
        Membership? sameAs(Membership other) =>
            members.where((m) => m.actor == other.actor && m.school == other.school).firstOrNull;
        final chosen = targetSchoolId != null
            ? members.where((m) => m.school == targetSchoolId).firstOrNull
            : selected == null
            ? members.where((m) => m.school == saved).firstOrNull ?? members.firstOrNull
            : sameAs(selected);
        final original = previous == null ? null : sameAs(previous.member);

        // A preview can go stale, so the pair and its rights are read again.
        // Old rights never come back on screen.
        Future<Workspace?> resolve(
          Membership? member,
          String? requested, {
          required bool exact,
        }) async {
          if (member == null || stale()) return null;
          try {
            final catalog = await client(member).getAcademicContext({'schoolId': member.school});
            if (stale()) return null;
            final years = yearsFor(catalog, member);
            final preferred = exact
                ? requested
                : targetSchoolId != null
                ? null
                : preference('year-v2-${auth.baseUrl}-${account.id}-${member.school}');
            final year =
                years.where((y) => y['id'] == preferred).firstOrNull ??
                years.where((y) => y['status'] == 'published').firstOrNull ??
                years.firstOrNull;
            if (exact && year?['id'] != requested) return null;
            final bound = client(member, year?['id'] as String?);
            final grants = await bound.effectiveGrants();
            if (stale() ||
                grants.kind != 'staff' ||
                grants.actorId != member.actor ||
                grants.schoolId != member.school) {
              return null;
            }
            final next = Workspace(member, catalog, year, grants, bound, account, members);
            return next.can('WORKSPACE_ACCESS') ? next : null;
          } on ApiError catch (error) {
            if (error.status != 403) rethrow;
            return null;
          }
        }

        var next = await resolve(chosen, yearId, exact: selected != null);
        if (stale()) return;
        final rejected = next == null && original != null;
        if (rejected) {
          next = await resolve(original, previous?.yearId, exact: true);
          if (stale()) return;
        }
        if (next == null) {
          _admission.value = Admission.restricted;
          return;
        }
        final status = await OnboardingService(next.client).accountStatus();
        if (stale()) return;
        final school = next.member.school;
        remember('school-v2-${auth.baseUrl}-${account.id}', school);
        if (next.yearId case final year?) {
          remember('year-v2-${auth.baseUrl}-${account.id}-$school', year);
        }
        if (status != null && !status.wizardCompleted) {
          final local = draft.registeredSchoolId == school ? draft : OnboardingDraft(account.id);
          local.registeredSchoolId = school;
          if (status.maxReachedStep > local.reached) local.reached = status.maxReachedStep;
          _setup = local;
        }
        Levit.batch(() {
          _switchRejected.value = rejected;
          _work.value = next;
          _admission.value = _setup == null ? Admission.ready : Admission.onboarding;
        });
      } catch (error) {
        if (stale()) return;
        final reason = cause(error);
        if (reason is AuthSessionExpired || reason is ApiError && reason.status == 401) {
          auth.clearCredentials();
          Levit.batch(() {
            _snapshot.value = null;
            _admission.value = Admission.anonymous;
          });
          return;
        }
        _admission.value = forbidden(error) ? Admission.restricted : Admission.error;
      }
    }, metadata: privateTask);
  }

  @override
  Future<String?> completeSignIn(AuthUser signedInUser) async {
    // Admission checks that the cookie belongs to this account.
    _signingInAs = signedInUser.id;
    return null;
  }

  @override
  Future<void> clearForApiUrlChange() async => throw UnsupportedError('Staff uses a fixed server');

  Future<void> logout() => runJoin<void>('logout', (task) async {
    _leaving = true;
    _setup = null;
    _signingInAs = null;
    _generation++;
    _requests.clear();
    Levit.batch(() {
      _snapshot.value = null;
      _portal.value = null;
      _work.value = null;
      _admission.value = Admission.loading;
    });
    var ok = false;
    try {
      ok = (await auth.signOut()).isSuccess;
    } on Object {
      ok = false;
    } finally {
      _leaving = false;
      if (!task.isCancelled && !isClosed) {
        _admission.value = ok ? Admission.anonymous : Admission.logoutFailed;
      }
    }
  }, metadata: privateTask);

  @override
  Future<void> onClose() async {
    _generation++;
    auth.clearCredentials();
    auth.httpClient.close();
    if (edayaHttpUsesBrowserCredentials) auth.businessHttpClient.close();
    await super.onClose();
  }
}
