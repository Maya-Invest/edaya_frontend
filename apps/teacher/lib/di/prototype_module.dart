import 'package:connectivity_plus/connectivity_plus.dart';
import '../navigation/record_access_transport.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../features/auth/session_storage.dart';
import '../features/account/teacher_portrait.dart';
import '../features/calendar/live_calendar_controller.dart';
import '../features/context/academic_year_controller.dart';
import '../features/context/teacher_context_controller.dart';
import '../features/context/teacher_workspace_catalog.dart';
import '../features/context/teacher_assignment_catalog.dart';
import '../features/evaluations/family_feedback_controller.dart';
import '../features/evaluations/live_evaluations_controller.dart';
import '../features/inbox/live_inbox_controller.dart';
import '../features/report_cards/live_report_cards_controller.dart';
import '../features/home/home_controller.dart';
import '../features/offline/teacher_outbox_controller.dart';
import '../live/prototype_runtime.dart';
import '../live/noop_push.dart';
import '../mock/mock_store.dart';
import '../navigation/notification_navigation.dart';
import '../app/router.dart';
import '../app/workspace_navigation.dart' show WorkspaceNavigation;

Future<void> initializeTeacherAuthenticatedContext(
  LevitScope scope, {
  bool findEligibleSchool = true,
  TeacherAssignmentCatalog? preview,
  String? preferredAssignment,
}) async {
  // Resolve dependencies before awaiting: the initiating route can be disposed.
  final session = scope.find<AppSessionController>();
  if (!session.hasSchoolSession) return;
  final year = scope.find<AcademicYearController>();
  final teacher = scope.find<TeacherContextController>();
  final outbox = scope.find<TeacherOutboxController>();
  final school = session.schoolIdHeader;
  final actor = session.actorIdHeader;
  bool current() =>
      !session.isClosed &&
      session.schoolIdHeader == school &&
      session.actorIdHeader == actor;
  await year.loadYears();
  if (!current()) return;
  final grantError = await session.refreshYearGrants();
  if (!current()) return;
  if (grantError != null) {
    teacher.recordLoadFailure(grantError);
    return;
  }
  await teacher.initializeFromSession(
    preview: preview,
    preferredAssignment: preferredAssignment,
  );
  if (!current()) return;
  if (findEligibleSchool &&
      (teacher.confirmedNoAssignments || year.confirmedNoPublishedYear) &&
      session.availableProfiles.value.length > 1) {
    final catalog = await loadTeacherSchoolChoices(
      scope.find<AuthClient>(),
      session,
      teacher,
      year,
    );
    if (!current()) return;
    final eligible = catalog
        .where(
          (school) =>
              school.options.isNotEmpty &&
              school.profile.schoolId != session.schoolIdHeader,
        )
        .firstOrNull;
    if (eligible != null) {
      year.clearSelection();
      final failure = await session.selectProfile(eligible.profile);
      if (failure == null) {
        await initializeTeacherAuthenticatedContext(
          scope,
          findEligibleSchool: false,
          preview: eligible.catalog,
        );
        return;
      }
    }
  }
  outbox.refreshBadge();
}

void registerPrototypeDependencies(
  LevitScope scope, {
  MockStore? store,
  bool live = false,
  CookieJar? cookieJar,
  AuthClient? authClient,
  PushNotificationService? pushNotifications,
  Stream<bool>? connections,
  bool includeBootstrap = true,
  DemoStore? demo,
}) {
  scope.put(() => SchoolClock(demo: demo != null));
  authClient ??= demo?.auth;
  scope.put<PrototypeRuntime>(() => PrototypeRuntime(live: live));
  final mock = scope.put<MockStore>(() => store ?? MockStore());
  scope.put<EdayaRouterRefresh>(() => EdayaRouterRefresh());
  scope.put<MockTeacherContextBridge>(
    () => MockTeacherContextBridge(store: mock),
  );

  if (live) {
    scope.put(() => ConversationNotificationNavigation());
    final resolvedCookieJar = cookieJar ?? CookieJar();
    if (authClient != null) {
      scope.put<CookieJar>(() => resolvedCookieJar);
      scope.put<AuthClient>(() => authClient!);
      scope.put<AppSettingsController>(
        () => AppSettingsController(
          initial: scope.findOrNull<DemoModeController>()?.settings,
          prefix: demo?.prefix ?? '',
        ),
      );
    } else {
      registerEdayaDependencies(
        scope,
        cookieJar: resolvedCookieJar,
        enableTestOtpInDebug: true,
      );
    }
    scope.lazyPut<TeacherPortraitSource>(
      () => TeacherPortraitSource(scope.find<AuthClient>()),
    );
    scope.put<SessionStorage>(() => SessionStorage(prefix: demo?.prefix ?? ''));
    registerSchoolClientFactory(
      scope,
      getAcademicYearId: () =>
          scope.find<AcademicYearController>().selectedYearId.value,
      getActorKind: () => 'teacher',
      decorateTransport: (transport) => RecordAccessTransport(
        transport,
        location: () =>
            scope.find<GoRouter>().routeInformationProvider.value.uri,
        onUnavailable: (owner) =>
            scope.find<GoRouter>().go('$owner?notice=access'),
      ),
      getActorId: () => scope.find<AppSessionController>().actorIdHeader,
      getSchoolId: () => scope.find<AppSessionController>().schoolIdHeader,
    );
    scope.put<PushNotificationService>(
      () =>
          pushNotifications ??
          (demo != null
              ? NoOpPushNotificationService()
              : FcmPushNotificationService(
                  schoolClientFactory: scope.find<SchoolClientFactory>(),
                  config: PushNotificationConfigs.teacher,
                  onNotificationOpened: (message) =>
                      handleTeacherNotificationOpened(scope, message),
                )),
    );
    scope.put<PendingInvitationStore>(() => PendingInvitationStore());
    scope.put<AppSessionController>(
      () => AppSessionController(
        selectFirstProfile: true,
        authClient: scope.find<AuthClient>(),
        sessionStorage: scope.find<SessionStorage>(),
        pushNotifications: scope.find<PushNotificationService>(),
        routerRefresh: scope.find<EdayaRouterRefresh>(),
        validateGrants: (grants) {
          if (grants.kind != 'teacher') {
            return systemL10n().accountNotLinkedToTeacher;
          }
          return null;
        },
        unauthorizedProfileMessage: () => systemL10n().signedInNoTeacherProfile,
        resolveAcademicYearId: () async {
          if (!scope.find<AppSessionController>().hasSchoolSession) return null;
          final academicYear = scope.find<AcademicYearController>();
          final selected = academicYear.selectedYearId.value;
          if (selected != null && selected.isNotEmpty) {
            return selected;
          }
          return null;
        },
        resolveActorKind: () => 'teacher',
      ),
    );
    scope.put<AcademicYearController>(
      () => AcademicYearController(
        sessionStorage: scope.find<SessionStorage>(),
        session: scope.find<AppSessionController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
    scope.put<TeacherContextController>(
      () => TeacherContextController(
        sessionStorage: scope.find<SessionStorage>(),
        session: scope.find<AppSessionController>(),
        academicYear: scope.find<AcademicYearController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
    scope.put<WorkspaceContext>(() {
      final session = scope.find<AppSessionController>();
      final year = scope.find<AcademicYearController>();
      final picker = scope.find<TeacherContextController>();
      return WorkspaceContext(
        () => (
          session.user.value?.id,
          session.schoolIdHeader,
          session.actorIdHeader,
          session.grants.value?.kind,
          session.isSigningOut.value,
          year.selectedYearId.value,
          picker.activeAssignmentId.value,
        ),
      );
    });
    scope.put<TeacherOutboxStore>(
      () => demo == null
          ? openTeacherOutboxStore()
          : SharedPrefsTeacherOutboxStore(storageKey: '${demo.prefix}outbox'),
    );
    scope.put<TeacherOutboxController>(
      () => TeacherOutboxController(
        connections:
            connections ??
            (demo == null
                ? Connectivity().onConnectivityChanged.map(
                    (states) => states.any((s) => s != ConnectivityResult.none),
                  )
                : null),
        scopedClient: (identity) => createEdayaSchoolClient(
          scope.find<AuthClient>(),
          getAcademicYearId: () => identity.academicYearId,
          getActorKind: () => identity.actorKind,
          getActorId: () => identity.actorId,
          getSchoolId: () => identity.schoolId,
        ),
        outboxStore: scope.find<TeacherOutboxStore>(),
        schoolClient: scope.find<SchoolClientFactory>(),
        context: () => teacherOutboxContextForSession(
          session: scope.find<AppSessionController>(),
          academicYearId: scope
              .find<AcademicYearController>()
              .selectedYearId
              .value,
        ),
      ),
    );
    if (includeBootstrap) {
      scope.put<AppBootstrapController>(
        () => AppBootstrapController(
          skipAnonymousNativeRestore: authClient == null,
          authClient: scope.find<AuthClient>(),
          sessionStorage: scope.find<SessionStorage>(),
          session: scope.find<AppSessionController>(),
          pushNotifications: scope.find<PushNotificationService>(),
          beforeRestore: demo == null
              ? scope.find<PendingInvitationStore>().hydrate
              : null,
          initializeAuthenticatedContext: () =>
              initializeTeacherAuthenticatedContext(scope),
        ),
      );
      scope.find<AppBootstrapController>().isReady.stream.listen((ready) {
        if (ready) {
          scope.find<EdayaRouterRefresh>().refresh();
        }
      });
    }
  } else {
    scope.put<AppSettingsController>(
      () => AppSettingsController(
        initial: scope.findOrNull<DemoModeController>()?.settings,
        prefix: demo?.prefix ?? '',
      ),
    );
    var signedIn = mock.isAuthenticated;
    mock.addListener(() {
      if (signedIn == mock.isAuthenticated) return;
      signedIn = mock.isAuthenticated;
      scope.find<EdayaRouterRefresh>().refresh();
    });
  }

  scope.put<GoRouter>(
    () => scope.find<EdayaRouterRefresh>().attach(
      createRouter(
        demo: demo != null,
        routerRefresh: scope.find<EdayaRouterRefresh>(),
        pendingInvitation: live ? scope.find<PendingInvitationStore>() : null,
        session: live ? scope.find<AppSessionController>() : null,
        onInvitationAccepted: () => initializeTeacherAuthenticatedContext(
          scope,
          findEligibleSchool: false,
        ),
        isAuthenticated: () {
          if (live) {
            return scope.find<AppSessionController>().isAuthenticated;
          }
          return mock.isAuthenticated;
        },
        isBootstrapping: () {
          if (!live || !includeBootstrap) {
            return false;
          }
          return !scope.find<AppBootstrapController>().isReady.value;
        },
      ),
    ),
  );
  scope.put<WorkspaceNavigation>(
    () => WorkspaceNavigation()..bind(scope.find<GoRouter>()),
  );
}

/// Adapts [MockStore] for shell chrome rebuilds in mock tests.
class MockTeacherContextBridge extends LevitController {
  MockTeacherContextBridge({required MockStore store}) : _store = store;

  final MockStore _store;
  MockStore get store => _store;
  LxReadable<int> get storeTick => store.revision;
}

void registerTeacherWorkspace(LevitScope scope) {
  scope.lazyPut<LiveCalendarController>(
    () => LiveCalendarController(
      clock: SchoolClock.of(scope),
      teacherContext: scope.find<TeacherContextController>(),
      academicYear: scope.find<AcademicYearController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  scope.lazyPut<LiveEvaluationsController>(
    () => LiveEvaluationsController(
      teacherContext: scope.find<TeacherContextController>(),
      academicYear: scope.find<AcademicYearController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  scope.lazyPut<LiveReportCardsController>(
    () => LiveReportCardsController(
      teacherContext: scope.find<TeacherContextController>(),
      academicYear: scope.find<AcademicYearController>(),
      evaluations: scope.find<LiveEvaluationsController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  scope.lazyPut<LiveFamilyFeedbackController>(
    () => LiveFamilyFeedbackController(
      teacherContext: scope.find<TeacherContextController>(),
      session: scope.find<AppSessionController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  scope.lazyPut<LiveInboxController>(
    () => LiveInboxController(
      session: scope.find<AppSessionController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  scope.lazyPut<LiveHomeController>(
    () => LiveHomeController(
      calendar: scope.find<LiveCalendarController>(),
      evaluations: scope.find<LiveEvaluationsController>(),
      familyFeedback: scope.find<LiveFamilyFeedbackController>(),
      reportCards: scope.find<LiveReportCardsController>(),
      inbox: scope.find<LiveInboxController>(),
    ),
  );
}
