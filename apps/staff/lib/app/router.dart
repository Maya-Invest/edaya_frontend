import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/nav.dart';
import '../core/scope.dart';
import '../core/session.dart';
import '../features/account/account.dart';
import '../features/account/security.dart';
import '../features/assessments/assessments.dart';
import '../features/attendance/class_attendance.dart';
import '../features/attendance/excuses.dart';
import '../features/calendar/calendar.dart';
import '../features/classes/class_head.dart';
import '../features/classes/classes.dart';
import '../features/corrections/corrections.dart';
import '../features/entry/invite.dart';
import '../features/entry/login.dart';
import '../features/entry/problem.dart';
import '../features/entry/support.dart';
import '../features/guardians/guardians.dart';
import '../features/incidents/incidents.dart';
import '../features/money/balance_check.dart';
import '../features/money/billing.dart';
import '../features/money/fees.dart';
import '../features/money/payments.dart';
import '../features/onboarding/onboarding.dart';
import '../features/reports/class_reports.dart';
import '../features/setup/school.dart';
import '../features/setup/administration.dart';
import '../features/setup/years.dart';
import '../features/setup/week_grid.dart';
import '../features/setup/levels.dart';
import '../features/setup/class_setup.dart';
import '../features/setup/subjects.dart';
import '../features/setup/scales.dart';
import '../features/setup/reference_lists.dart';
import '../features/setup/measures.dart';
import '../features/setup/questionnaires.dart';
import '../features/setup/notification_rules.dart';
import '../features/setup/sent_log.dart';
import '../features/setup/access_profiles.dart';
import '../features/setup/hub.dart';
import '../features/staff/staff.dart';
import '../features/talk/announcements.dart';
import '../features/talk/campaigns.dart';
import '../features/talk/conversations.dart';
import '../features/talk/inbox.dart';
import '../features/teachers/teachers.dart';
import '../features/students/students.dart';
import '../features/teaching/teaching.dart';
import '../features/today/today.dart';
import '../features/tools/imports.dart';
import '../features/tools/planner_page.dart';
import '../features/timetable/class_timetable.dart';
import 'places.dart';
import 'shell.dart';
import 'way_back.dart';

/// Pages that open whether or not a school does.
bool _public(String path) =>
    path == '/login/demo' && demoLogin ||
    path == '/support' ||
    path == '/invite' ||
    path.startsWith('/invite/') ||
    path.startsWith('/account_linking/');

const _setup = <(Setup, Widget)>[
  (Setup.profile, SchoolPage()),
  (Setup.preferences, AdministrationPage()),
  (Setup.access, AccessProfilesPage()),
  (Setup.academic, YearsPage()),
  (Setup.grid, WeekGridPage()),
  (Setup.levels, LevelsPage()),
  (Setup.classes, ClassSetupPage()),
  (Setup.subjects, SubjectsPage()),
  (Setup.scales, ScalesPage()),
  (Setup.disciplines, ReferencePage(Reference.disciplines)),
  (Setup.categories, ReferencePage(Reference.categories)),
  (Setup.placements, ReferencePage(Reference.placements)),
  (Setup.roles, ReferencePage(Reference.roles)),
  (Setup.measures, MeasuresPage()),
  (Setup.questionnaires, QuestionnairesPage()),
  (Setup.notifications, NotificationRulesPage()),
  (Setup.log, SentLogPage()),
];

GoRouter buildRouter({
  required Session session,
  required Nav nav,
  required Drafts drafts,
  required Listenable admission,
  String? initialLocation,
}) {
  final root = GlobalKey<NavigatorState>();

  GoRoute bare(String path, Widget Function(GoRouterState state) view) => GoRoute(
    path: path,
    pageBuilder: (_, state) => NoTransitionPage(key: ValueKey(path), child: view(state)),
  );

  /// A page and the records under it share one key, so opening a record keeps
  /// the list, its scroll and its checked rows.
  List<GoRoute> page(
    String path,
    Widget Function(Map<String, String> at) view, {
    bool Function(bool Function(String permission) can)? opens,
    bool records = false,
  }) => [
    for (final tail in [
      '',
      if (records) ...const ['/:id', '/:id/:tab'],
    ])
      GoRoute(
        path: '$path$tail',
        pageBuilder: (_, state) {
          final base = path.replaceAllMapped(
            RegExp(r':(\w+)'),
            (m) => state.pathParameters[m[1]] ?? '',
          );
          final child = view(state.pathParameters);
          return NoTransitionPage(
            key: ValueKey(base),
            child: opens == null ? child : Gate(opens, child: child),
          );
        },
      ),
  ];

  final router = GoRouter(
    navigatorKey: root,
    initialLocation: initialLocation,
    refreshListenable: admission,
    onEnter: (context, current, next, _) async {
      // A peek opens over the page, so what is typed there is safe.
      if (onlyPeeks(current.uri, next.uri)) return const Allow();
      if (drafts.saving) return const Block.stop();
      if (!drafts.dirty || current.uri == next.uri) return const Allow();
      final page = root.currentContext;
      if (page == null || !page.mounted) return const Allow();
      return await drafts.confirmLeave(page) ? const Allow() : const Block.stop();
    },
    redirect: (_, state) {
      final path = state.uri.path;
      if (_public(path)) return null;
      // The ready-made people exist only on a server on this computer.
      if (path == '/login/demo') return Nav.link('/login', state.uri.queryParameters);
      final atLogin = path == '/login';
      switch (session.admission.value) {
        case Admission.loading:
          return legacyRedirect(state.uri);
        case Admission.anonymous:
          return atLogin
              ? null
              : Nav.link('/login', {'returnTo': '${state.uri}' == '/' ? null : '${state.uri}'});
        case Admission.onboarding:
          return path == '/onboarding' || path == '/account/security' ? null : '/onboarding';
        case Admission.restricted || Admission.error || Admission.logoutFailed:
          return path == '/account/security' || path == '/problem'
              ? null
              : Nav.link('/problem', {
                  'returnTo': atLogin
                      ? state.uri.queryParameters['returnTo']
                      : '${state.uri}' == '/'
                      ? null
                      : '${state.uri}',
                });
        case Admission.ready:
          if (atLogin || path == '/problem' || path == '/onboarding') {
            final back = safeReturn(state.uri.queryParameters['returnTo']);
            return legacyRedirect(Uri.parse(back)) ?? back;
          }
          return legacyRedirect(state.uri);
      }
    },
    errorBuilder: (context, _) => LWatch(() {
      // Until the session is known, the address may still be sent elsewhere.
      if (session.admission.value == Admission.loading) {
        return const Scaffold(body: Center(child: Loader()));
      }
      return Scaffold(
        body: EmptyState(
          icon: Icons.explore_off_outlined,
          title: context.t('This page does not exist', 'Cette page n’existe pas'),
          action: FilledButton(
            onPressed: () => context.nav.open('/dashboard'),
            child: Text(context.t('Go to Today', 'Aller à Aujourd’hui')),
          ),
        ),
      );
    }),
    routes: [
      bare('/login', (_) => const LoginPage()),
      bare('/login/demo', (_) => const LoginPage(demo: true)),
      bare('/problem', (_) => const AdmissionProblem()),
      bare('/invite', (state) => InvitePage(state.uri)),
      bare('/invite/:role/:token', (state) => InvitePage(state.uri)),
      bare('/account_linking/:role/:token', (state) => InvitePage(state.uri)),
      bare('/onboarding', (_) => const OnboardingPage()),
      bare('/support', (_) => const SupportPage()),
      bare('/account/security', (_) => const SecurityPage()),
      ShellRoute(
        builder: (_, state, child) => Shell(child: child),
        routes: [
          ...page('/dashboard', (_) => const TodayPage()),
          ...page('/account', (_) => const AccountPage()),
          ...page('/account/notifications', (_) => const AccountPage()),
          ...page('/classes', (_) => const ClassesPage(), opens: Place.classes.opens),
          ...page(
            '/classes/:class/students',
            (at) => StudentsPage(
              classId: at['class'],
              above: ClassHead(at['class']!, ClassTab.students),
            ),
            opens: ClassTab.students.opens,
            records: true,
          ),
          ...page(
            '/classes/:class/timetable',
            (at) => ClassTimetablePage(at['class']!),
            opens: ClassTab.timetable.opens,
            records: true,
          ),
          ...page(
            '/classes/:class/attendance',
            (at) => ClassAttendancePage(at['class']!),
            opens: ClassTab.attendance.opens,
            records: true,
          ),
          ...page(
            '/classes/:class/evaluations',
            (at) => AssessmentsPage(at['class']!),
            opens: ClassTab.evaluations.opens,
            records: true,
          ),
          ...page(
            '/classes/:class/teaching',
            (at) => TeachingPage(at['class']!),
            opens: ClassTab.teaching.opens,
            records: true,
          ),
          ...page(
            '/classes/:class/report-cards',
            (at) => ClassReportsPage(at['class']!),
            opens: ClassTab.reports.opens,
            records: true,
          ),
          ...page(
            '/school/students',
            (_) => const StudentsPage(),
            opens: Place.students.opens,
            records: true,
          ),
          ...page(
            '/school/guardians',
            (_) => const GuardiansPage(),
            opens: Place.guardians.opens,
            records: true,
          ),
          ...page(
            '/school/events',
            (_) => const IncidentsPage(),
            opens: Place.incidents.opens,
            records: true,
          ),
          ...page(
            '/school/corrections',
            (_) => const CorrectionsPage(),
            opens: Place.corrections.opens,
            records: true,
          ),
          ...page(
            '/account/inbox',
            (_) => const InboxPage(),
            opens: Place.inbox.opens,
            records: true,
          ),
          ...page(
            '/school/messages',
            (_) => const ConversationsPage(),
            opens: Place.messages.opens,
            records: true,
          ),
          ...page(
            '/school/announcements',
            (_) => const AnnouncementsPage(),
            opens: Place.announcements.opens,
            records: true,
          ),
          ...page(
            '/school/family-feedback',
            (_) => const CampaignsPage(),
            opens: Place.feedback.opens,
            records: true,
          ),
          ...page('/school/calendar', (_) => const CalendarPage(), opens: Place.calendar.opens),
          ...page(
            '/school/teachers',
            (_) => const TeachersPage(),
            opens: Place.teachers.opens,
            records: true,
          ),
          ...page(
            '/school/staff',
            (_) => const StaffPage(),
            opens: Place.staff.opens,
            records: true,
          ),
          ...page(
            '/school/excuses',
            (_) => const ExcusesPage(),
            opens: (can) => can('ATTENDANCE_READ'),
            records: true,
          ),
          for (final (place, view) in const [
            (Place.imports, ImportsPage()),
            (Place.planner, PlannerPage()),
          ])
            ...page(place.path, (_) => PlaceGate(place, child: view), records: true),
          ...page(
            '/finance/billing',
            (_) => const BillingPage(),
            opens: Place.billing.opens,
            records: true,
          ),
          ...page(
            '/finance/payment',
            (_) => const PaymentsPage(),
            opens: Place.payments.opens,
            records: true,
          ),
          ...page('/finance/checks', (_) => const BalanceCheckPage(), records: true),
          ...page('/finance/fees', (_) => const FeesPage(), opens: Place.fees.opens, records: true),
          ShellRoute(
            builder: (_, _, child) => SetupFrame(child: child),
            routes: [
              ...page('/configuration', (_) => const SetupPage(), opens: Place.setup.opens),
              for (final (at, view) in _setup)
                ...page(at.path, (_) => view, opens: at.opens, records: true),
            ],
          ),
        ],
      ),
    ],
  );
  void report() => nav.report(router.routerDelegate.currentConfiguration.uri);
  router.routerDelegate.addListener(report);
  nav
    ..pageOf = pageOf
    ..attach(router);
  return router;
}
