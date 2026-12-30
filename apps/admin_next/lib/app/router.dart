import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/nav.dart';
import '../core/scope.dart';
import '../core/session.dart';
import '../features/access/accounts.dart';
import '../features/access/integrations.dart';
import '../features/access/operators.dart';
import '../features/account/account.dart';
import '../features/login/login.dart';
import '../features/monitoring/audit.dart';
import '../features/monitoring/deliveries.dart';
import '../features/monitoring/jobs.dart';
import '../features/overview/overview.dart';
import '../features/schools/invitations.dart';
import '../features/schools/organizations.dart';
import '../features/schools/schools.dart';
import '../features/settings/settings.dart';
import '../features/support/cases.dart';
import '../features/support/grants.dart';
import '../ui/controls.dart';
import '../ui/form.dart';
import '../ui/lang.dart';
import 'destinations.dart';
import 'shell.dart';

GoRouter buildRouter({
  required Session session,
  required Nav nav,
  required Drafts drafts,
  required Listenable admission,
  String? initialLocation,
}) {
  final root = GlobalKey<NavigatorState>();
  GoRoute page(Destination place, Widget view) => GoRoute(
    path: place.path,
    pageBuilder: (_, state) => NoTransitionPage(
      key: ValueKey(place.path),
      child: Gate(place, child: view),
    ),
  );
  final router = GoRouter(
    navigatorKey: root,
    initialLocation: initialLocation,
    refreshListenable: admission,
    onEnter: (context, current, next, _) async {
      if (drafts.saving) return const Block.stop();
      if (!drafts.dirty || current.uri == next.uri) return const Allow();
      final page = root.currentContext;
      if (page == null || !page.mounted) return const Allow();
      return await drafts.confirmLeave(page) ? const Allow() : const Block.stop();
    },
    redirect: (_, state) {
      final legacy = legacyRedirect(state.uri);
      if (legacy != null) return legacy;
      final atLogin = state.uri.path == '/login';
      return switch (session.admission.value) {
        Admission.anonymous when !atLogin => Uri(
          path: '/login',
          queryParameters: state.uri.toString() == '/' ? null : {'returnTo': '${state.uri}'},
        ).toString(),
        // A refusal needs its explanation, which lives in the shell.
        Admission.ready ||
        Admission.restricted ||
        Admission.error when atLogin => safeReturn(state.uri.queryParameters['returnTo']),
        _ => null,
      };
    },
    errorBuilder: (context, _) => Scaffold(
      body: EmptyState(
        icon: Icons.explore_off_outlined,
        title: context.t('This page does not exist', 'Cette page n’existe pas'),
        action: FilledButton(
          onPressed: () => context.nav.open('/'),
          child: Text(context.t('Go to the overview', 'Aller à la vue d’ensemble')),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: '/login',
        pageBuilder: (_, _) => const NoTransitionPage(child: LoginPage()),
      ),
      ShellRoute(
        builder: (_, state, child) => Shell(child: child),
        routes: [
          page(Destination.overview, const OverviewPage()),
          page(Destination.schools, const SchoolsPage()),
          page(Destination.organizations, const OrganizationsPage()),
          page(Destination.invitations, const InvitationsPage()),
          page(Destination.cases, const CasesPage()),
          page(Destination.grants, const GrantsPage()),
          page(Destination.accounts, const AccountsPage()),
          page(Destination.deliveries, const DeliveriesPage()),
          page(Destination.jobs, const JobsPage()),
          page(Destination.audit, const AuditPage()),
          page(Destination.operators, const OperatorsPage()),
          page(Destination.integrations, const IntegrationsPage()),
          page(Destination.settings, const SettingsPage()),
          GoRoute(
            path: '/account',
            pageBuilder: (_, _) =>
                const NoTransitionPage(key: ValueKey('/account'), child: AccountPage()),
          ),
        ],
      ),
    ],
  );
  void report() => nav.report(router.routerDelegate.currentConfiguration.uri);
  router.routerDelegate.addListener(report);
  nav.attach(router);
  return router;
}
