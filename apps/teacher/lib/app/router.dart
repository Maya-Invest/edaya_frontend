import '../features/context/teacher_context_controller.dart';
import '../features/evaluations/live_evaluations_controller.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../di/prototype_module.dart';
import '../features/classes/daily_attendance_page.dart';
import '../features/classes/incidents_page.dart';
import 'package:edaya_shared/edaya_shared.dart'
    hide AccountProfilePage, LoginPage, SettingsPage;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'teacher_page.dart';
import 'workspace_navigation.dart';
import '../features/classes/new_record_form.dart';
import '../features/classes/class_page.dart';
import '../features/classes/pupil_page.dart';
import '../features/teaching/progress_page.dart';
import '../features/report_cards/report_cards_page.dart';
import '../features/account/account_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/evaluations/evaluation_form.dart';
import '../features/evaluations/evaluations_page.dart';
import '../features/report_cards/report_comment_page.dart';
import '../features/evaluations/family_feedback_page.dart';
import '../features/home/home_page.dart';
import '../features/inbox/inbox_page.dart';
import '../features/login/login_page.dart';
import '../features/session/session_detail_page.dart';

GoRouter createRouter({
  bool demo = false,
  required Listenable routerRefresh,
  required bool Function() isAuthenticated,
  bool Function()? isBootstrapping,
  PendingInvitationStore? pendingInvitation,
  Future<void> Function()? onInvitationAccepted,
}) {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    overridePlatformDefaultLocation: demo,
    initialLocation: '/login',
    onEnter: workspaceCanEnter,
    refreshListenable: routerRefresh,
    redirect: (context, state) {
      if (isBootstrapping?.call() ?? false) {
        return null;
      }
      final loggedIn = isAuthenticated();
      final onLogin = state.matchedLocation == '/login';
      if (isInvitationRoutePath(state.matchedLocation)) {
        return demo ? '/home' : null;
      }
      if (loggedIn &&
          onLogin &&
          pendingInvitation?.resumeAfterLogin == true &&
          pendingInvitation?.routePath != null) {
        return pendingInvitation!.routePath;
      }
      if (!loggedIn && !onLogin) {
        return Uri(
          path: '/login',
          queryParameters: {'next': state.uri.toString()},
        ).toString();
      }
      if (loggedIn && onLogin) {
        return _localTarget(state);
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/account_linking/teacher/:token',
        redirect: (_, state) => accountLinkingInvitationRoute(state.uri),
      ),
      GoRoute(
        path: '/invite/teacher/:token',
        builder: (context, state) => InvitationPage(
          profileKind: 'teacher',
          token: mobileInvitationToken(state.uri),
          routePath: accountLinkingInvitationRoute(state.uri),
          onContinueToLogin: () async {
            if (context.mounted) context.go('/login');
          },
          onAccepted: () async {
            await onInvitationAccepted?.call();
            if (context.mounted) context.go('/home');
          },
        ),
      ),
      GoRoute(path: '/profiles', redirect: (_, state) => _localTarget(state)),
      ShellRoute(
        builder: (context, state, child) => LWatch(() {
          final session = context.levit.findOrNull<AppSessionController>();
          return LScope(
            name: 'teacher-workspace',
            args: [session?.user.value?.id],
            configure: session == null ? null : registerTeacherWorkspace,
            child: child,
          );
        }),
        routes: [
          workspaceRoute(
            path: '/home',
            builder: (_, _) => const HomePage(),
            routes: [
              GoRoute(
                path: 'avis/:feedbackId',
                redirect: (_, s) =>
                    '/evaluations/avis/${s.pathParameters['feedbackId']}',
              ),
            ],
          ),
          workspaceRoute(
            path: '/calendar',
            builder: (_, _) => const CalendarPage(),
            routes: [
              for (final tail in ['', '/attendance', '/logbook'])
                GoRoute(
                  path: 'lesson/:id$tail',
                  redirect: (_, s) =>
                      _sessionLocation(s, logbook: tail == '/logbook'),
                ),
            ],
          ),
          workspaceRoute(
            path: '/session/:id',
            builder: (_, s) => SessionDetailPage(
              key: ValueKey(s.pathParameters['id']),
              sessionId: s.pathParameters['id']!,
              logbook: s.uri.queryParameters['tab'] == 'logbook',
            ),
            routes: [
              for (final entry in ['attendance', 'logbook'])
                GoRoute(
                  path: entry,
                  redirect: (_, s) =>
                      _sessionLocation(s, logbook: entry == 'logbook'),
                ),
            ],
          ),
          workspaceRoute(
            path: '/progress',
            builder: (_, _) => const ProgressPage(),
            routes: [
              GoRoute(
                path: 'cahier/:id',
                redirect: (_, s) => _sessionLocation(s, logbook: true),
              ),
            ],
          ),
          for (final path in ['/classes', '/class-roll', '/class-roll/editor'])
            GoRoute(path: path, redirect: (_, _) => '/home'),
          GoRoute(
            path: '/class-roll/context',
            redirect: (_, _) => '/home/context',
          ),
          for (final path in [
            '/class-roll/:classId/:studentId',
            '/home/student/:classId/:studentId',
          ])
            GoRoute(
              path: path,
              redirect: (_, s) => Uri(
                pathSegments: [
                  '',
                  'classes',
                  s.pathParameters['classId']!,
                  'student',
                  s.pathParameters['studentId']!,
                ],
              ).toString(),
            ),
          workspaceRoute(
            path: '/classes/:classId',
            builder: (_, s) => ClassPage(
              key: ValueKey(s.pathParameters['classId']),
              classId: s.pathParameters['classId']!,
            ),
            routes: [
              record(
                'student/:studentId',
                (context) => context.tr.student,
                (s) => PupilPage(
                  classId: s.pathParameters['classId']!,
                  studentId: s.pathParameters['studentId']!,
                ),
              ),
            ],
          ),
          workspaceRoute(
            path: '/classes/:classId/attendance',
            builder: (_, s) => DailyAttendancePage(
              key: ValueKey(s.pathParameters['classId']),
              classId: s.pathParameters['classId']!,
              initialDate: DateTime.tryParse(
                s.uri.queryParameters['date'] ?? '',
              ),
            ),
          ),
          workspaceRoute(
            path: '/classes/:classId/discipline',
            builder: (_, s) => IncidentsPage(
              key: ValueKey(s.uri.path),
              classId: s.pathParameters['classId']!,
            ),
          ),
          workspaceRoute(
            path: '/incidents',
            builder: (_, _) => const IncidentsPage(),
            routes: [
              record(
                'new',
                (context) => context.tr.reportAnIncident,
                (s) => NewRecordForm(
                  message: false,
                  classId: s.uri.queryParameters['class'],
                  studentId: s.uri.queryParameters['pupil'],
                ),
                wide: true,
              ),
              record(
                ':classId/:incidentId',
                (context) => context.tr.incident,
                (s) => IncidentPage(
                  key: ValueKey(s.uri.toString()),
                  classId: s.pathParameters['classId']!,
                  incidentId: s.pathParameters['incidentId']!,
                  mode: s.uri.queryParameters['mode'],
                ),
                wide: true,
              ),
            ],
          ),
          workspaceRoute(
            path: '/evaluations',
            builder: (_, state) => _periodPage(
              state,
              EvaluationsPage(
                assessmentId: state.uri.queryParameters['assessment'],
              ),
            ),
            routes: [
              record(
                'create',
                (context) => context.tr.createAssessment,
                (s) => const EvaluationCreatePage(),
              ),
              GoRoute(
                path: ':evaluationId/marks',
                redirect: (_, state) => Uri(
                  path: '/evaluations',
                  queryParameters: {
                    'assessment': state.pathParameters['evaluationId']!,
                  },
                ).toString(),
              ),
              record(
                'subject-comment/:classId/:periodId/:studentId',
                (context) => context.tr.reportComment,
                (s) => ReportCardCommentPage(
                  classId: s.pathParameters['classId']!,
                  periodId: s.pathParameters['periodId']!,
                  rosterId: s.pathParameters['studentId']!,
                  subjectId: s.uri.queryParameters['subject'],
                ),
              ),
            ],
          ),
          workspaceRoute(
            path: '/evaluations/avis',
            builder: (_, state) => FamilyFeedbackListPage(
              listVisible: state.uri.path == '/evaluations/avis',
            ),
            routes: [
              record(
                ':feedbackId',
                (context) => context.tr.teacherTaskFamilyFeedback,
                (s) => FamilyFeedbackDetailPage(
                  feedbackId: s.pathParameters['feedbackId']!,
                ),
                wide: true,
              ),
            ],
          ),
          workspaceRoute(
            path: '/report-cards',
            builder: (_, state) => _periodPage(state, const ReportCardsPage()),
            routes: [
              GoRoute(
                path: ':classId/:periodId',
                redirect: (context, s) async {
                  final scope = LScope.of(context)!;
                  await initializeTeacherAuthenticatedContext(scope);
                  final teacher = scope.find<TeacherContextController>();
                  final options = teacher.assignments.value.where(
                    (a) => a.classGroupId == s.pathParameters['classId'],
                  );
                  final own =
                      options
                          .where(
                            (a) => a.id == teacher.activeAssignmentId.value,
                          )
                          .firstOrNull ??
                      options.firstOrNull;
                  if (own == null) return '/report-cards?notice=access';
                  await teacher.selectAssignment(own.id);
                  return Uri(
                    path: own.isHomeroom ? '/report-cards' : '/evaluations',
                    queryParameters: {'period': s.pathParameters['periodId']!},
                  ).toString();
                },
              ),
              GoRoute(
                path: ':classId/:periodId/:rosterId',
                onExit: workspaceCanExit,
                redirect: (context, s) async {
                  final teacher = context.levit
                      .find<TeacherContextController>();
                  final options = teacher.assignments.value
                      .where(
                        (a) => a.classGroupId == s.pathParameters['classId'],
                      )
                      .toList();
                  if (options.any((a) => a.isHomeroom)) return null;
                  final own =
                      options
                          .where(
                            (a) => a.id == teacher.activeAssignmentId.value,
                          )
                          .firstOrNull ??
                      options.firstOrNull;
                  if (own?.classSubjectId == null) {
                    return '/report-cards?notice=access';
                  }
                  await teacher.selectAssignment(own!.id);
                  return '/evaluations/subject-comment/${s.pathParameters['classId']}/${s.pathParameters['periodId']}/${s.pathParameters['rosterId']}?subject=${own.classSubjectId}';
                },
                pageBuilder: (context, s) => RecordSheetPage(
                  key: s.pageKey,
                  title: context.tr.reportCard,
                  wide: true,
                  child: ReportCardCommentPage(
                    key: ValueKey(s.matchedLocation),
                    classId: s.pathParameters['classId']!,
                    periodId: s.pathParameters['periodId']!,
                    rosterId: s.pathParameters['rosterId']!,
                    next: switch (s.extra) {
                      final List<dynamic> pupils => pupils.cast<String>(),
                      _ => const [],
                    },
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/evaluations/report-cards/:classId/:periodId',
            redirect: (_, s) =>
                '/report-cards/${s.pathParameters['classId']}/${s.pathParameters['periodId']}',
          ),
          GoRoute(
            path: '/evaluations/report-cards/:classId/:periodId/:rosterId',
            redirect: (_, s) =>
                '/report-cards/${s.pathParameters['classId']}/${s.pathParameters['periodId']}/${s.pathParameters['rosterId']}',
          ),
          workspaceRoute(
            path: '/inbox',
            builder: (_, _) => const InboxPage(),
            routes: [
              record(
                'new',
                (context) => context.tr.newConversation,
                (s) => NewRecordForm(
                  message: true,
                  classId: s.uri.queryParameters['class'],
                  studentId: s.uri.queryParameters['pupil'],
                ),
                wide: true,
              ),
              workspaceRoute(
                path: 'conversation/:conversationId',
                builder: (context, s) => TeacherPage(
                  title: context.tr.conversation,
                  parent: '/inbox',
                  child: ConversationPage(
                    conversationId: s.pathParameters['conversationId']!,
                    framed: true,
                  ),
                ),
              ),
              record(
                'message/:id',
                (context) => context.tr.messageDefaultTitle,
                (s) => MessageDetailPage(messageId: s.pathParameters['id']!),
              ),
            ],
          ),
          workspaceRoute(
            path: '/account',
            builder: (_, _) => const AccountPage(),
            routes: [
              record(
                'profile',
                (context) => context.tr.myAccount,
                (s) => const WorkspacePage(child: AccountProfilePage()),
              ),
              record(
                'settings',
                (context) => context.tr.preferences,
                (s) => const SettingsPage(),
              ),
            ],
          ),
          GoRoute(path: '/settings', redirect: (_, _) => '/account/settings'),
        ],
      ),
      GoRoute(
        path: '/message/:id',
        redirect: (context, state) =>
            '/inbox/message/${state.pathParameters['id']}',
      ),
    ],
  );
}

GoRoute record(
  String path,
  String Function(BuildContext) title,
  Widget Function(GoRouterState) build, {
  bool wide = false,
}) => GoRoute(
  path: path,
  onExit: workspaceCanExit,
  pageBuilder: (context, s) => RecordSheetPage(
    key: s.pageKey,
    title: title(context),
    wide: wide,
    child: KeyedSubtree(
      key: ValueKey((
        s.matchedLocation,
        s.uri.queryParameters['mode'],
        s.uri.queryParameters['subject'],
      )),
      child: build(s),
    ),
  ),
);

String _localTarget(GoRouterState state) {
  final uri = Uri.tryParse(state.uri.queryParameters['next'] ?? '/home');
  return uri != null &&
          !uri.hasAuthority &&
          !uri.hasScheme &&
          uri.path.startsWith('/') &&
          !['/login', '/profiles'].contains(uri.path)
      ? uri.toString()
      : '/home';
}

String _sessionLocation(GoRouterState s, {required bool logbook}) => Uri(
  pathSegments: ['', 'session', s.pathParameters['id']!],
  queryParameters: logbook ? {'tab': 'logbook'} : null,
).toString();

// Redirects run above the authenticated shell. Apply the requested period
// once the destination has a workspace, including on a cold deep link.
Widget _periodPage(GoRouterState state, Widget child) {
  final period =
      state.uri.queryParameters['period'] ?? state.pathParameters['periodId'];
  if (period == null) return child;
  return LScope(
    name: 'report-period',
    args: [period],
    configure: (scope) {
      final evaluations = scope.findOrNull<LiveEvaluationsController>();
      final current = scope.findOrNull<WorkspaceContext>()?.capture();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (evaluations == null ||
            evaluations.isClosed ||
            scope.isClosing ||
            current?.call() == false)
          return;
        evaluations.selectPeriod(period);
      });
    },
    child: child,
  );
}
