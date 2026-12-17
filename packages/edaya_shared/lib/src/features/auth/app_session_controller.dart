import 'dart:async';
import '../../demo/demo_store.dart';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../access/school_client.dart';
import '../../app/router_refresh.dart';
import '../../config/api_base_url_config.dart';
import '../../l10n/l10n_lookup.dart';
import '../invite/invitation_deep_link.dart';
import '../invite/pending_invitation_store.dart';
import '../push/push_notifications.dart';
import 'auth_session_storage.dart';
import 'login_session.dart';

typedef GrantValidator = String? Function(api.EffectiveGrantsResponse grants);

/// Root session state shared across auth screens.
class AppSessionController extends LevitController
    with LevitTasksMixin
    implements LoginSession {
  AppSessionController({
    required AuthClient authClient,
    required AuthSessionStorage sessionStorage,
    required PushNotificationService pushNotifications,
    required EdayaRouterRefresh routerRefresh,
    required GrantValidator validateGrants,
    required String Function() unauthorizedProfileMessage,
    Future<String?> Function()? resolveAcademicYearId,
    String? Function()? resolveActorKind,
    bool Function()? allowUnlinkedIdentity,
    Future<void> Function()? onSignOut,
    this.selectFirstProfile = false,
  }) : _authClient = authClient,
       _sessionStorage = sessionStorage,
       _pushNotifications = pushNotifications,
       _routerRefresh = routerRefresh,
       _validateGrants = validateGrants,
       _unauthorizedProfileMessage = unauthorizedProfileMessage,
       _resolveAcademicYearId = resolveAcademicYearId,
       _resolveActorKind = resolveActorKind,
       _allowUnlinkedIdentity = allowUnlinkedIdentity,
       _onSignOut = onSignOut;

  /// Opt-in for apps whose workspace picker owns school selection.
  final bool selectFirstProfile;
  final AuthClient _authClient;
  final AuthSessionStorage _sessionStorage;
  final PushNotificationService _pushNotifications;
  final EdayaRouterRefresh _routerRefresh;
  final GrantValidator _validateGrants;
  final String Function() _unauthorizedProfileMessage;
  final Future<String?> Function()? _resolveAcademicYearId;
  final String? Function()? _resolveActorKind;
  final bool Function()? _allowUnlinkedIdentity;
  final Future<void> Function()? _onSignOut;

  String? _academicYearIdHeader;
  String? _actorKindHeader;
  String? _pinnedActorId;
  String? _pinnedSchoolId;
  String? _pinnedActorKind;

  final _user = LxVar<AuthUser?>(null, isSensitive: true);
  late final user = _user.asReadable;
  final _grants = LxVar<api.EffectiveGrantsResponse?>(null, isSensitive: true);
  late final grants = _grants.asReadable;
  final _availableProfiles = LxVar<List<SchoolAuthorizationProfile>>(
    const [],
    isSensitive: true,
  );
  late final availableProfiles = _availableProfiles.asReadable;
  String? get actorIdHeader => grants.value?.actorId;
  String? get schoolIdHeader => grants.value?.schoolId;
  final _isBootstrapping = LxVar(true);
  late final isBootstrapping = _isBootstrapping.asReadable;
  final _isSigningOut = LxVar(false);
  late final isSigningOut = _isSigningOut.asReadable;

  bool get isAuthenticated => user.value != null;

  bool get allowUnlinkedIdentity => _allowUnlinkedIdentity?.call() ?? false;

  DemoStore? get demo =>
      _authClient is DemoAuthClient ? _authClient.store : null;
  String get _prefix => demo?.prefix ?? '';

  bool get hasSchoolSession => grants.value != null;

  bool get needsProfileSelection =>
      grants.value == null &&
      _pinnedActorId == null &&
      availableProfiles.value.length > 1;

  int _intent = 0;
  int _activeIntent = 0;
  bool get _current => !isClosed && _activeIntent == _intent;

  // Identity and storage writes share one queue. Push has its own serialized
  // generation and must not hold up a session while waiting for APNs.
  // A newer intent invalidates older responses before it enters the queue.
  Future<T> _transition<T>(Future<T> Function() work, {bool replace = true}) {
    final intent = replace ? ++_intent : _intent;
    return runQueued<T>('session', (task) async {
      _activeIntent = intent;
      return work();
    });
  }

  (String, String, String, String?)? _pushProfile;

  void _registerPush() {
    final account = user.value;
    final selected = grants.value;
    if (!_current || account == null || selected == null) return;
    final profile = (
      account.id,
      selected.schoolId,
      selected.actorId,
      _actorKindHeader,
    );
    final service = _pushNotifications;
    if (_pushProfile == profile &&
        !(service is FcmPushNotificationService && service.needsRetry)) {
      return;
    }
    _pushProfile = profile;
    unawaited(
      _pushNotifications.registerForAuthenticatedUser().catchError((
        Object error,
      ) {
        if (_pushProfile == profile) _pushProfile = null;
      }),
    );
  }

  Future<void> restoreSession() => _transition(() => _restoreSession());

  Future<void> _restoreSession() async {
    if (!_current) return;
    _isBootstrapping.value = true;

    try {
      if (demo case final local?) {
        final error = await _loadSchoolSession(local.user);
        if (!_current) return;
        if (error != null) throw StateError(error);
        _routerRefresh.refresh();
        return;
      }
      if (await _sessionStorage.isLoggedOut()) {
        return;
      }

      final result = await _authClient.getSession();
      if (!_current) return;
      if (!result.isSuccess || result.data == null) {
        return;
      }

      final error = await _loadSchoolSession(result.data!.user);
      if (!_current) return;
      if (error != null) {
        if (allowUnlinkedIdentity) {
          await _completeIdentityOnly(result.data!.user);
        } else {
          await _clearLocalSession(persistCookies: false);
        }
      } else {
        _registerPush();
      }
    } finally {
      _isBootstrapping.value = false;
    }
  }

  @override
  Future<String?> completeSignIn(AuthUser signedInUser) =>
      _transition(() => _completeSignIn(signedInUser));

  Future<String?> _completeSignIn(AuthUser signedInUser) async {
    if (!_current) return _unauthorizedProfileMessage();
    if (demo != null) return null;
    final error = await _loadSchoolSession(signedInUser);
    if (!_current) return _unauthorizedProfileMessage();
    if (error != null) {
      if (allowUnlinkedIdentity) {
        await _completeIdentityOnly(signedInUser);
        return null;
      }
      return error;
    }

    await _sessionStorage.markLoggedIn();
    await _sessionStorage.persist(_authClient);
    _registerPush();
    _routerRefresh.refresh();
    return null;
  }

  Future<void> signOut() {
    if (demo != null) return Future.value();
    _isSigningOut.value = true;
    return _signingOut ??= _transition(
      _signOut,
    ).whenComplete(() => _signingOut = null);
  }

  Future<void>? _signingOut;

  Future<void> _signOut() async {
    if (demo != null) {
      return;
    }

    _isSigningOut.value = true;
    try {
      await _pushNotifications.unregister();
      try {
        await _authClient.signOut();
      } finally {
        await _sessionStorage.markLoggedOut();
        await _clearLocalSession();
        await _onSignOut?.call();
        _routerRefresh.refresh();
      }
    } finally {
      _isSigningOut.value = false;
    }
  }

  /// Clears local auth state after switching API endpoints.
  ///
  /// This intentionally does not call the remote sign-out endpoint because the
  /// app may already be pointing at a different server.
  @override
  Future<void> clearForApiUrlChange() => _transition(() async {
    await _clearForApiUrlChange();
    _routerRefresh.refresh();
  });

  /// Finish the switch before constructing the invitation's login controller.
  /// The redirect itself updates the router, so no refresh can interrupt it.
  FutureOr<String?> prepareInvitation(Uri uri, PendingInvitationStore pending) {
    final backend = invitationBackend(uri);
    final target = ApiBaseUrlConfig.invitationTarget(backend);
    if (demo != null ||
        backend == null ||
        target == null ||
        target == _authClient.baseUrl) {
      return null;
    }
    return _transition<String?>(() async {
      if (_authClient.baseUrl == target) return null;
      await pending.clear();
      await _clearForApiUrlChange();
      await ApiBaseUrlConfig.selectInvitationBackend(backend);
      return _authClient.baseUrl == target ? null : guardianLoginRoute;
    });
  }

  Future<void> _clearForApiUrlChange() async {
    if (demo != null) return;
    final push = _pushNotifications;
    if (push is FcmPushNotificationService) await push.dispose();
    await _sessionStorage.markLoggedOut();
    await _clearLocalSession();
  }

  /// Re-fetches effective grants (e.g. after academic year selection for staff).
  Future<String?> refreshGrants() =>
      _transition(() => _refreshGrants(), replace: false);

  /// The initial teacher year load already has a verified profile. Always
  /// reauthorize that profile for the year, without relisting every school.
  Future<String?> refreshYearGrants() =>
      _transition(() => _refreshGrants(forYear: true), replace: false);

  Future<String?> _refreshGrants({bool forYear = false}) async {
    if (!_current) return _unauthorizedProfileMessage();
    if (user.value == null) {
      return null;
    }

    final current = grants.value;
    final error = await _loadSchoolSession(
      user.value!,
      reuseProfile:
          forYear &&
          current != null &&
          current.actorId == _pinnedActorId &&
          current.schoolId == _pinnedSchoolId,
    );
    if (!_current) return _unauthorizedProfileMessage();
    if (error == null && grants.value != null) {
      _registerPush();
    }
    return error;
  }

  Future<void> _completeIdentityOnly(AuthUser signedInUser) async {
    _user.value = signedInUser;
    _grants.value = null;
    await _sessionStorage.markLoggedIn();
    await _sessionStorage.persist(_authClient);
    _routerRefresh.refresh();
  }

  Future<String?> selectProfile(SchoolAuthorizationProfile profile) =>
      _transition(() => _selectProfile(profile));

  Future<String?> _selectProfile(SchoolAuthorizationProfile profile) async {
    if (!_current) return _unauthorizedProfileMessage();
    final signedInUser = user.value;
    if (signedInUser == null) {
      return _unauthorizedProfileMessage();
    }
    if (profile.actorId != _pinnedActorId ||
        profile.schoolId != _pinnedSchoolId ||
        profile.kind != _pinnedActorKind) {
      final push = _pushNotifications;
      if (push is FcmPushNotificationService) push.invalidateProfile();
      _pushProfile = null;
    }
    _pinnedActorId = profile.actorId;
    _pinnedSchoolId = profile.schoolId;
    _pinnedActorKind = profile.kind;
    _grants.value = null;
    await _persistPinnedProfile();
    final error = await _loadSchoolSession(signedInUser);
    if (!_current) return _unauthorizedProfileMessage();
    if (error == null && grants.value != null) {
      _registerPush();
      _routerRefresh.refresh();
    }
    return error;
  }

  Future<String?> _loadSchoolSession(
    AuthUser signedInUser, {
    bool reuseProfile = false,
  }) async {
    final schoolClient = await _createSchoolClient();
    if (!_current) return _unauthorizedProfileMessage();
    try {
      if (!reuseProfile) await _resolveProfile(schoolClient);
      if (!_current) return _unauthorizedProfileMessage();
      if (needsProfileSelection) {
        _user.value = signedInUser;
        _grants.value = null;
        _routerRefresh.refresh();
        return null;
      }
      final effectiveGrants = await schoolClient.effectiveGrants();
      if (!_current) return _unauthorizedProfileMessage();
      final validationError = _validateGrants(effectiveGrants);
      if (validationError != null) {
        return validationError;
      }
      _user.value = signedInUser;
      _grants.value = effectiveGrants;
      _routerRefresh.refresh();
      return null;
    } on api.ApiError catch (error) {
      if (error.status == 401) {
        return _unauthorizedProfileMessage();
      }
      return systemL10n().schoolSessionUnavailable;
    } on Object {
      return systemL10n().schoolSessionUnavailable;
    }
  }

  Future<api.SchoolClient> _createSchoolClient() async {
    if (_resolveAcademicYearId != null) {
      _academicYearIdHeader = await _resolveAcademicYearId();
    }
    _actorKindHeader = _pinnedActorKind ?? _resolveActorKind?.call();
    return createEdayaSchoolClient(
      _authClient,
      getAcademicYearId: () => _academicYearIdHeader,
      getActorKind: () => _actorKindHeader,
      getActorId: () => _pinnedActorId ?? grants.value?.actorId,
      getSchoolId: () => _pinnedSchoolId ?? grants.value?.schoolId,
    );
  }

  Future<void> _resolveProfile(api.SchoolClient schoolClient) async {
    final rows = await schoolClient.authorizationProfiles();
    if (!_current) return;
    final profiles =
        [
          for (final row in rows)
            SchoolAuthorizationProfile(
              kind: row['kind'] as String? ?? '',
              actorId: row['actorId'] as String? ?? '',
              schoolId: row['schoolId'] as String? ?? '',
              schoolName: row['schoolName'] as String? ?? '',
              schoolShortName: row['schoolShortName'] as String? ?? '',
            ),
        ].where(
          (profile) =>
              profile.actorId.isNotEmpty && profile.schoolId.isNotEmpty,
        );
    final expectedKind = _resolveActorKind?.call();
    final matches = [
      for (final profile in profiles)
        if (expectedKind == null || profile.kind == expectedKind) profile,
    ];
    _availableProfiles.value = matches;
    await _restorePinnedProfile();
    if (!_current) return;
    final pinned = matches.where(
      (profile) =>
          profile.actorId == _pinnedActorId &&
          profile.schoolId == _pinnedSchoolId,
    );
    if (pinned.length == 1) {
      _pinnedActorKind = pinned.single.kind;
      return;
    }
    _pinnedActorId = null;
    _pinnedSchoolId = null;
    _pinnedActorKind = null;
    if (matches.length == 1 || (selectFirstProfile && matches.isNotEmpty)) {
      matches.sort((a, b) => a.schoolName.compareTo(b.schoolName));
      _pinnedActorId = matches.first.actorId;
      _pinnedSchoolId = matches.first.schoolId;
      _pinnedActorKind = matches.first.kind;
      await _persistPinnedProfile();
    }
  }

  Future<void> _restorePinnedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    _pinnedActorId ??= prefs.getString('${_prefix}edaya_selected_actor_id');
    _pinnedSchoolId ??= prefs.getString('${_prefix}edaya_selected_school_id');
    _pinnedActorKind ??= prefs.getString('${_prefix}edaya_selected_actor_kind');
  }

  Future<void> _persistPinnedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (_pinnedActorId == null || _pinnedSchoolId == null) {
      await prefs.remove('${_prefix}edaya_selected_actor_id');
      await prefs.remove('${_prefix}edaya_selected_school_id');
      await prefs.remove('${_prefix}edaya_selected_actor_kind');
      return;
    }
    await prefs.setString('${_prefix}edaya_selected_actor_id', _pinnedActorId!);
    await prefs.setString(
      '${_prefix}edaya_selected_school_id',
      _pinnedSchoolId!,
    );
    await prefs.setString(
      '${_prefix}edaya_selected_actor_kind',
      _pinnedActorKind ?? '',
    );
  }

  Future<void> _clearLocalSession({bool persistCookies = true}) async {
    _user.value = null;
    _grants.value = null;
    _pushProfile = null;
    _availableProfiles.value = const [];
    _pinnedActorId = null;
    _pinnedSchoolId = null;
    _pinnedActorKind = null;
    _academicYearIdHeader = null;
    _actorKindHeader = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('${_prefix}edaya_selected_actor_id');
    await prefs.remove('${_prefix}edaya_selected_school_id');
    await prefs.remove('${_prefix}edaya_selected_actor_kind');
    if (persistCookies) {
      await _sessionStorage.clearCookies();
      _authClient.clearCredentials();
    }
  }
}

class SchoolAuthorizationProfile {
  const SchoolAuthorizationProfile({
    required this.kind,
    required this.actorId,
    required this.schoolId,
    required this.schoolName,
    required this.schoolShortName,
  });

  final String kind;
  final String actorId;
  final String schoolId;
  final String schoolName;
  final String schoolShortName;

  String get label => schoolShortName.isEmpty ? schoolName : schoolShortName;
}
