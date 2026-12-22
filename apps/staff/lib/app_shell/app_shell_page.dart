import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:edaya_staff/app_shell/staff_menu_controller.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/common/widgets/preferences.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/features/account_profile/account_profile_page.dart';
import 'package:edaya_staff/app_shell/widgets/navigation.dart';
import 'package:edaya_staff/features/dashboard/dashboard_page.dart';
import 'package:edaya_staff/features/staff/staff_page.dart';
import 'package:edaya_staff/features/students/students_page.dart';
import 'package:edaya_staff/features/guardians/guardians_page.dart';
import 'package:edaya_staff/features/class_teaching/class_teaching_page.dart';
import 'package:edaya_staff/features/incidents/incidents_page.dart';
import 'package:edaya_staff/features/payment_ledger/ledger_page.dart';
import 'package:edaya_staff/features/finance_checks/finance_checks_page.dart';
import 'package:edaya_staff/features/attendance/daily_attendance_page.dart';
import 'package:edaya_staff/features/assessments/assessments_page.dart';
import 'package:edaya_staff/features/class_timetable/class_timetable_page.dart';
import 'package:edaya_staff/features/school_calendar/school_calendar_page.dart';
import 'package:edaya_staff/features/tools/tools_page.dart';
import 'package:edaya_staff/features/report_cards/class_reports_page.dart';
import 'package:edaya_staff/features/corrections/corrections_page.dart';
import 'package:edaya_staff/features/teachers/teachers_page.dart';
import 'package:edaya_staff/features/teachers/hub/teacher_assignment_hub_page.dart';
import 'package:edaya_staff/features/school_profile/school_profile_page.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_page.dart';
import 'package:edaya_staff/features/discipline_catalog/discipline_catalog_page.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profiles_page.dart';
import 'package:edaya_staff/features/academic_calendar/academic_calendar_page.dart';
import 'package:edaya_staff/features/school_notifications/school_notifications_page.dart';
import 'package:edaya_staff/features/notification_log/notification_log_page.dart';
import 'package:edaya_staff/features/personal_inbox/personal_inbox_page.dart';
import 'package:edaya_staff/features/family_feedback/campaigns_page.dart';
import 'package:edaya_staff/features/feedback_templates/feedback_templates_page.dart';
import 'package:edaya_staff/features/announcements/announcements_page.dart';
import 'package:edaya_staff/features/fees/fees_page.dart';
import 'package:edaya_staff/features/billing/billing_page.dart';
import 'package:edaya_staff/features/school_administration/school_administration_page.dart';
import 'package:edaya_staff/features/school_messages/school_messages_page.dart';
import 'package:edaya_staff/features/grade_scales/grade_scales_page.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_page.dart';
import 'package:edaya_staff/features/class_groups/class_groups_page.dart';
import 'package:edaya_staff/features/subject_catalog/subject_catalog_page.dart';
import 'package:edaya_staff/features/period_grid/period_grid_page.dart';

class AppShellPage extends LScopedView<AppShellController> {
  const AppShellPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ShellDataController>(
      () => ShellDataController(scope.find<StaffSession>(), work),
    );
    scope.put<AppShellController>(
      () => AppShellController(
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
        work,
      ),
    );
    scope.put<StaffMenuController>(
      () => StaffMenuController(
        scope.find<AppShellController>(),
        scope.find<SettingsController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, AppShellController controller) {
    final session = controller.session;
    final data = context.levit.find<ShellDataController>();
    final layout = Desk.navigation(MediaQuery.sizeOf(context));
    final desktop = layout != DeskNavigation.drawer;
    final small =
        layout == DeskNavigation.rail || (desktop && !controller.pinned);
    final menu = context.levit.find<StaffMenuController>();
    final shell = Scaffold(
      key: menu.scaffold,
      drawerEnableOpenDragGesture: !desktop,
      onDrawerChanged: menu.drawerChanged,
      drawer: desktop && !small
          ? null
          : Drawer(
              width: (MediaQuery.sizeOf(context).width * .85).clamp(0, 320),
              shape: const RoundedRectangleBorder(),
              child: const SafeArea(child: Navigation(false, false)),
            ),
      body: SafeArea(
        child: Row(
          children: [
            if (desktop) ...[
              SizedBox(
                width: small ? Desk.rail : Desk.sidebar,
                child: Navigation(small, true),
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: Column(
                children: [
                  _header(
                    context,
                    controller,
                    data,
                    desktop: desktop,
                    small: small,
                  ),
                  const Divider(height: 1),
                  LSelectorBuilder(
                    () => data.failed,
                    (failed) => !failed
                        ? const SizedBox.shrink()
                        : MaterialBanner(
                            content: Text(
                              context.t(
                                'Classes et effectifs indisponibles.',
                                'Classes and counts unavailable.',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: data.refresh,
                                child: Text(context.t('Réessayer', 'Retry')),
                              ),
                            ],
                          ),
                  ),
                  if (session.switchRejected)
                    MaterialBanner(
                      content: Text(
                        context.t(
                          'Choix indisponible. Votre établissement et votre année ont été conservés.',
                          'That choice is unavailable. Your previous school and year are still selected.',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: session.dismissSwitchError,
                          child: Text(context.t('Fermer', 'Dismiss')),
                        ),
                      ],
                    ),
                  Expanded(
                    child: Overlay.wrap(
                      child: _destination(context, controller),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return LSelectorBuilder(
      () => controller.profileOpen,
      (covered) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: covered,
            child: ExcludeFocus(
              excluding: covered,
              child: IgnorePointer(
                ignoring: covered,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(
                      LogicalKeyboardKey.keyK,
                      control: true,
                    ): menu.startSearch,
                    const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
                        menu.startSearch,
                  },
                  child: Focus(
                    autofocus: true,
                    skipTraversal: true,
                    child: shell,
                  ),
                ),
              ),
            ),
          ),
          if (covered) Positioned.fill(child: AccountProfilePage(work)),
        ],
      ),
    );
  }

  Widget _header(
    BuildContext context,
    AppShellController controller,
    ShellDataController data, {
    required bool desktop,
    required bool small,
  }) => LWatch(() {
    final account = controller.account;
    final showOwnership = controller.showSchoolOwnership;
    final role = context.roleName(controller.identity?.role);
    final initials = controller.identity?.initials;
    return ColoredBox(
      color: context.colors.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              if (!desktop)
                Builder(
                  builder: (ctx) => IconButton(
                    tooltip: MaterialLocalizations.of(ctx).openAppDrawerTooltip,
                    onPressed: Scaffold.of(ctx).openDrawer,
                    icon: const Icon(Icons.menu),
                  ),
                ),
              LWatch(() {
                final back = controller.router.related;
                if (back == null || controller.route.from != null) {
                  return const SizedBox.shrink();
                }
                final label = WorkspaceNavigation.resolve(
                  back,
                )?.link?.title(context);
                return IconButton(
                  tooltip: [
                    MaterialLocalizations.of(context).backButtonTooltip,
                    ?label,
                  ].join(' · '),
                  icon: const BackButtonIcon(),
                  onPressed: controller.router.backToCaller,
                );
              }),
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: desktop ? Desk.group : 0,
                  ),
                  child: Semantics(
                    header: true,
                    child: LWatch(
                      () => Text(
                        _pageTitle(context, controller, data),
                        key: const ValueKey('staff-page-title'),
                        style: context.type.titleLarge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
              const Preferences(),
              if (desktop &&
                  role != null &&
                  MediaQuery.sizeOf(context).width -
                          (small ? Desk.rail : Desk.sidebar) >=
                      768 &&
                  _fits(context, account, role))
                ExcludeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(account, style: context.type.titleSmall),
                      Text(role, style: context.type.bodySmall),
                    ],
                  ),
                ),
              FocusScope(
                node: controller.accountTrigger,
                child: PopupMenuButton<AccountAction>(
                  tooltip: account,
                  icon: initials == null || initials.isEmpty
                      ? const Icon(Icons.account_circle_outlined)
                      : ExcludeSemantics(
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: context.colors.primaryContainer,
                            foregroundColor: context.colors.onPrimaryContainer,
                            child: FittedBox(
                              child: Padding(
                                padding: const EdgeInsets.all(Desk.micro),
                                child: Text(
                                  initials,
                                  style: context.type.labelMedium,
                                ),
                              ),
                            ),
                          ),
                        ),
                  onSelected: controller.accountAction,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: AccountAction.profile,
                      child: Text(context.t('Mon profil', 'My profile')),
                    ),
                    const PopupMenuItem(
                      value: AccountAction.notifications,
                      child: Text('Notifications'),
                    ),
                    PopupMenuItem(
                      value: AccountAction.security,
                      child: Text(
                        context.t('Sécurité du compte', 'Account security'),
                      ),
                    ),
                    if (showOwnership)
                      PopupMenuItem(
                        value: AccountAction.ownership,
                        child: Text(
                          context.t('Propriété de l’école', 'School ownership'),
                        ),
                      ),
                    PopupMenuItem(
                      value: AccountAction.support,
                      child: Text(context.t('Assistance', 'Support')),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: AccountAction.logout,
                      child: Text(context.t('Se déconnecter', 'Sign out')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  });

  Widget _destination(
    BuildContext context,
    AppShellController controller,
  ) => LBuilder(controller.screen, (route) {
    return switch (route.denied ? null : route.milestone) {
      'R002' => AccountNotificationsPage(work),
      'R001' || 'R001D' => const PersonalInboxPage(),
      'R024' || 'R026' || 'R027' || 'R028' => ClassTeachingPage(route.classId!),
      'R086' || 'R086D' => const IncidentsPage(),
      'R080' => LedgerPage(work),
      'R070' => _ToolsTask(controller, child: FinanceChecksPage(work)),
      'R004' || 'R005' => DailyAttendancePage(key: ValueKey(route.classId)),
      'R006' ||
      'R008' ||
      'R009' => AssessmentsPage(route.classId!, key: ValueKey(route.classId)),
      'R029' || 'R031' || 'R032' || 'R033' => ClassTimetablePage(
        route.classId!,
        key: ValueKey(route.classId),
      ),
      'R084' => const SchoolCalendarPage(),
      'R069' => ToolsPage(work),
      'R011' || 'R012' => StaffLayers(
        panel: route.reportId == null
            ? null
            : ReportPage(
                route.classId!,
                route.reportId!,
                key: ValueKey((route.classId, route.reportId)),
              ),
        onClose: () {
          final uri = controller.route.uri;
          controller.router.returnTo(
            Uri(
              pathSegments: ['', ...uri.pathSegments.take(3)],
              queryParameters: {...uri.queryParametersAll}
                ..removeWhere(
                  (key, _) => key.startsWith('modal') || key == 'reportVersion',
                ),
            ),
          );
        },
        child: ClassReportsPage(route.classId!, key: ValueKey(route.classId)),
      ),
      'R085' => const CorrectionsPage(),
      'R037' => const FeedbackTemplatesPage(),
      'R087' || 'R089' || 'R090' || 'R091' || 'R092' => const CampaignsPage(),
      'R071' => _ToolsTask(controller, child: const TeacherAssignmentHubPage()),
      'R082P' => const SchoolAdministrationPage(ownership: false),
      'R082O' => const SchoolAdministrationPage(ownership: true),
      'R096' || 'R096D' => const SchoolMessagesPage(),
      'R078' || 'R079' => FeesPage(work),
      'R074' || 'R075' || 'R076' || 'R077' => BillingPage(work),
      'R083' || 'R083D' => const AnnouncementsPage(),
      'R054' => SchoolProfilePage(work),
      'R039' => const GradeScalesPage(),
      'R061' => const GradeLevelsPage(),
      'R057' ||
      'R059' ||
      'R060' => const GradeLevelsPage(childBuilder: ClassGroupsPage.forLevel),
      'R063' => const GradeLevelsPage(
        childBuilder: SubjectCatalogPage.forLevel,
      ),
      'R065' || 'R066' || 'R067' || 'R067D' => SubjectCatalogPage(work),
      'R050' => PeriodGridPage(work),
      'R041' || 'R042' => const SchoolNotificationsPage(),
      'R040' || 'R040D' => const NotificationLogPage(),
      'R035' => AcademicCalendarPage(work),
      'R051' || 'R051D' => PermissionProfilesPage(work),
      'R045' => const DisciplineCatalogPage(),
      'R044' => const ReferenceCatalogPage(
        ReferenceCatalogKind.academicDisciplines,
      ),
      'R047' => const ReferenceCatalogPage(
        ReferenceCatalogKind.placementStatuses,
      ),
      'R048' => const ReferenceCatalogPage(ReferenceCatalogKind.staffRoles),
      'R049' => const ReferenceCatalogPage(
        ReferenceCatalogKind.subjectCategories,
      ),
      _ when route.allowed => switch (route.collection!) {
        Destination.dashboard => const DashboardPage(),
        Destination.students => StudentsPage(key: ValueKey(route.classId)),
        Destination.guardians => const GuardiansPage(),
        Destination.teachers => const TeachersPage(),
        Destination.staff => const StaffPage(),
      },
      _ => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Desk.inset,
          children: [
            Text(
              route.denied || route.destination != null
                  ? context.t('Accès refusé', 'Access denied')
                  : context.t('Page indisponible', 'Page unavailable'),
              style: context.type.titleLarge,
            ),
            TextButton(
              onPressed: controller.dashboard,
              child: Text(
                context.t('Retour au tableau de bord', 'Back to dashboard'),
              ),
            ),
          ],
        ),
      ),
    };
  });

  String _pageTitle(
    BuildContext context,
    AppShellController shell,
    ShellDataController data,
  ) {
    final route = shell.screen.value;
    final t = context.t;
    // Directory access is separate from workspace route authorization.
    if (route.denied || (route.destination != null && !route.allowed)) {
      return 'EDAYA';
    }
    final title = switch (route.milestone) {
      'R044' || 'R047' || 'R048' || 'R049' =>
        ReferenceCatalogKind.values
            .firstWhere((k) => k.id == route.milestone)
            .title(context.labels),
      'R045' => t('Sanctions et récompenses', 'Sanctions and rewards'),
      'R070' => t('Contrôles financiers', 'Finance checks'),
      'R071' => t('Affectations des enseignants', 'Teacher assignments'),
      'R063' ||
      'R065' ||
      'R066' ||
      'R067' ||
      'R067D' => t('Matières', 'Subjects'),
      'R057' || 'R059' || 'R060' => t('Classes', 'Classes'),
      'R082O' => t('Propriété de l’école', 'School ownership'),
      'R002' => 'Notifications',
      _ => shell.activeLink?.title(context) ?? 'EDAYA',
    };
    return [title, ?data.classNames[route.classId]].join(' · ');
  }

  bool _fits(BuildContext context, String account, String role) {
    for (final (value, style) in [
      (account, context.type.titleSmall),
      (role, context.type.bodySmall),
    ]) {
      final measure = TextPainter(
        text: TextSpan(text: value, style: style),
        maxLines: 1,
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      )..layout(maxWidth: 300);
      final overflow = measure.didExceedMaxLines;
      measure.dispose();
      if (overflow) return false;
    }
    return true;
  }
}

class _ToolsTask extends StatelessWidget {
  const _ToolsTask(this.controller, {required this.child});
  final AppShellController controller;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    void tools() =>
        controller.router.returnTo(Uri(path: '/configuration/tools'));
    return StaffReveal(
      kind: StaffPresentation.task,
      onDismiss: tools,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: Desk.inset),
            child: TextButton.icon(
              onPressed: tools,
              icon: const BackButtonIcon(),
              label: Text(context.t('Outils', 'Tools')),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
