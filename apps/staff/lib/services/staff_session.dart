import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/onboarding/data/onboarding_draft.dart';
import 'package:edaya_staff/features/onboarding/data/onboarding_service.dart';
import 'package:edaya_staff/services/preferences.dart';
import 'package:edaya_staff/services/rust_api.dart';

const privateTask = LevitTaskMetadata(sensitive: true);

enum Admission {
  loading,
  anonymous,
  restricted,
  error,
  onboarding,
  ready,
  logoutFailed,
}

class StaffSession extends LevitController
    with LevitTasksMixin
    implements LoginSession {
  StaffSession(this.auth);
  final AuthClient auth;
  final _admission = LxVar(Admission.loading);
  LxReadable<Admission> get admission => _admission.asReadable;
  final _snapshot = LxVar<AuthSessionSnapshot?>(null, isSensitive: true);
  AuthSessionSnapshot? get snapshot => _snapshot.value;
  AuthUser? get account => snapshot?.user;
  OnboardingDraft? _setup;
  OnboardingDraft? get setup => _setup;
  String? get onboardingInvitationId => _setup?.invitationId;
  Future<void> startOnboarding(String invitationId) async {
    final user = account;
    if (isClosed || _leaving || user == null || invitationId.isEmpty) return;
    final existing = OnboardingDraft.load(user.id);
    _setup = existing.invitationId == invitationId && !existing.finished
        ? existing
        : (OnboardingDraft(user.id)..invitationId = invitationId);
    _setup!.save();
    _work.value = null;
    _admission.value = Admission.onboarding;
  }

  final _portal = LxVar<String?>(null);
  String? get portal => _portal.value;
  final _work = LxVar<Workspace?>(null, isSensitive: true);
  Workspace? get work => _work.value;
  SchoolClient client([Membership? member, String? year]) =>
      schoolClient(auth, member, year);
  final _switchRejected = LxVar(false);
  bool get switchRejected => _switchRejected.value;
  void dismissSwitchError() => _switchRejected.value = false;
  String? _signingInAs;
  int _generation = 0;
  bool _leaving = false;
  Future<void> retry() =>
      admission.value == Admission.logoutFailed ? logout() : restore();

  Future<void> restore({
    Membership? selected,
    String? yearId,
    String? targetSchoolId,
  }) async {
    if (_leaving || isClosed) return;
    final ticket = ++_generation;
    final previous = selected == null ? null : work;
    _setup = null;
    _snapshot.value = null;
    _portal.value = null;
    _work.value = null;
    _admission.value = Admission.loading;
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
        if (targetSchoolId == null &&
            selected == null &&
            (draft.pendingInvitation || draft.committed)) {
          _setup = draft;
          _admission.value = Admission.onboarding;
          return;
        }
        final profiles = await client().authorizationProfiles();
        if (stale()) return;
        if (profiles.isEmpty && selected == null && targetSchoolId == null) {
          try {
            await client().effectiveGrants();
          } on ApiError catch (error) {
            if (stale()) return;
            if (error.status != 401 && error.status != 403) rethrow;
            _setup = draft;
            _admission.value = Admission.onboarding;
            return;
          }
          if (stale()) return;
        }
        final members =
            profiles
                .where((m) => m['kind'] == 'staff')
                .map(Membership.new)
                .toList()
              ..sort((a, b) => a.actor.compareTo(b.actor));
        if (members.isEmpty) {
          _portal.value = profiles
              .map((entry) => entry['kind'])
              .whereType<String>()
              .where(const {'teacher', 'student', 'guardian'}.contains)
              .firstOrNull;
        }
        final saved = preference('school-v2-${auth.baseUrl}-${account.id}');
        final chosen = targetSchoolId != null
            ? members.where((m) => m.school == targetSchoolId).firstOrNull
            : selected == null
            ? members.where((m) => m.school == saved).firstOrNull ??
                  members.firstOrNull
            : members
                  .where(
                    (m) =>
                        m.actor == selected.actor &&
                        m.school == selected.school,
                  )
                  .firstOrNull;
        final original = previous == null
            ? null
            : members
                  .where(
                    (m) =>
                        m.actor == previous.member.actor &&
                        m.school == previous.schoolId,
                  )
                  .firstOrNull;
        // A preview can go stale. Revalidate the prior pair and its grants
        // before using it as a fallback. Never put old grants back on screen.
        Future<Workspace?> resolve(
          Membership? member,
          String? requested, {
          required bool exact,
        }) async {
          if (member == null || stale()) return null;
          try {
            final catalog = await client(
              member,
            ).getAcademicContext({'schoolId': member.school});
            if (stale()) return null;
            final years = yearsFor(catalog, member);
            final preferred = exact
                ? requested
                : targetSchoolId != null
                ? null
                : preference(
                    'year-v2-${auth.baseUrl}-${account.id}-${member.school}',
                  );
            final year =
                years.where((y) => y['id'] == preferred).firstOrNull ??
                years.where((y) => y['status'] == 'published').firstOrNull ??
                years.firstOrNull;
            if (exact && year?['id'] != requested) return null;
            final bound = client(member, year?['id']);
            final grants = await bound.effectiveGrants();
            if (stale() ||
                grants.kind != 'staff' ||
                grants.actorId != member.actor ||
                grants.schoolId != member.school) {
              return null;
            }
            final next = Workspace(
              member,
              catalog,
              year,
              grants,
              bound,
              account,
              members,
            );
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
        final member = next.member, year = next.year;
        final status = await OnboardingService(next.client).accountStatus();
        if (stale()) return;
        _switchRejected.value = rejected;
        remember('school-v2-${auth.baseUrl}-${account.id}', member.school);
        if (year != null) {
          remember(
            'year-v2-${auth.baseUrl}-${account.id}-${member.school}',
            year['id'],
          );
        }
        if (status != null && !status.wizardCompleted) {
          final local = draft.registeredSchoolId == member.school
              ? draft
              : OnboardingDraft(account.id);
          local.registeredSchoolId = member.school;
          if (status.maxReachedStep > local.reached) {
            local.reached = status.maxReachedStep;
          }
          _setup = local;
        }
        Levit.batch(() {
          _work.value = next;
          _admission.value = _setup == null
              ? Admission.ready
              : Admission.onboarding;
        });
      } catch (error) {
        if (stale()) return;
        if (error is AuthSessionExpired ||
            error is ApiError && error.status == 401) {
          auth.clearCredentials();
          _snapshot.value = null;
          _admission.value = Admission.anonymous;
          return;
        }
        _admission.value = error is ApiError && error.status == 403
            ? Admission.restricted
            : Admission.error;
      }
    }, metadata: privateTask);
  }

  @override
  Future<String?> completeSignIn(AuthUser signedInUser) async {
    // Recheck the cookie identity after the OTP task releases its scope.
    _signingInAs = signedInUser.id;
    return null;
  }

  @override
  Future<void> clearForApiUrlChange() async =>
      throw UnsupportedError('Staff uses a fixed Rust origin');
  Future<void> logout() => runJoin<void>('logout', (task) async {
    _leaving = true;
    _setup = null;
    _signingInAs = null;
    _generation++;
    _snapshot.value = null;
    _portal.value = null;
    _work.value = null;
    _admission.value = Admission.loading;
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
