import 'package:edaya_staff/common/copy.dart';
import 'package:flutter/material.dart';

enum WorkspaceModule {
  dashboard('Tableau de bord', 'Dashboard', Icons.dashboard_outlined),
  inbox('Boîte de réception', 'Inbox', Icons.mail_outline),
  school('École', 'School', Icons.business_outlined),
  classes('Classes', 'Classes', Icons.groups_outlined),
  finance('Finances', 'Finance', Icons.account_balance_wallet_outlined),
  configuration('Configuration', 'Settings', Icons.settings_outlined);

  const WorkspaceModule(this._fr, this._en, this.icon);
  final String _fr, _en;
  final IconData icon;
  String label(StaffLabels labels) => labels.t(_fr, _en);
  String title(BuildContext context) => label(context.labels);
}

/// Shared by expanded, rail and drawer navigation. Each list is any-of.
/// Effective year, scope and expiration checks belong to Workspace.can.
enum WorkspaceLink {
  dashboard(
    'R072',
    WorkspaceModule.dashboard,
    'Tableau de bord',
    'Dashboard',
    Icons.dashboard_outlined,
    [],
  ),
  personalInbox(
    'R001',
    WorkspaceModule.inbox,
    'Ma boîte de réception',
    'Personal inbox',
    Icons.inbox_outlined,
    [],
  ),
  schoolMessages(
    'R096',
    WorkspaceModule.inbox,
    'Messages de l’école',
    'School messages',
    Icons.forum_outlined,
    ['SCHOOL_MESSAGES_READ', 'TEACHER_MESSAGES_REVIEW'],
  ),
  corrections(
    'R085',
    WorkspaceModule.inbox,
    'Corrections',
    'Corrections',
    Icons.fact_check_outlined,
    [
      'GRADE_VALIDATE',
      'ATTENDANCE_VALIDATE',
      'CLASS_LOGBOOK_VALIDATE',
      'DISCIPLINE_VALIDATE',
      'REPORT_CARD_REVIEW_COMMENTS',
      'REPORT_CARD_PUBLISH',
    ],
  ),
  students(
    'R102',
    WorkspaceModule.school,
    'Élèves',
    'Students',
    Icons.school_outlined,
    ['STUDENT_READ'],
  ),
  guardians(
    'R093',
    WorkspaceModule.school,
    'Responsables',
    'Guardians',
    Icons.family_restroom_outlined,
    ['PARENT_READ'],
  ),
  staff(
    'R097',
    WorkspaceModule.school,
    'Personnel',
    'Staff',
    Icons.badge_outlined,
    ['STAFF_READ'],
  ),
  teachers(
    'R113',
    WorkspaceModule.school,
    'Enseignants',
    'Teachers',
    Icons.co_present_outlined,
    ['STAFF_READ'],
  ),
  calendar(
    'R084',
    WorkspaceModule.school,
    'Calendrier scolaire',
    'School calendar',
    Icons.calendar_month_outlined,
    ['TIMETABLE_READ'],
  ),
  announcements(
    'R083',
    WorkspaceModule.school,
    'Annonces',
    'Announcements',
    Icons.campaign_outlined,
    [],
  ),
  familyFeedback(
    'R087',
    WorkspaceModule.school,
    'Retour des familles',
    'Family feedback',
    Icons.rate_review_outlined,
    [
      'FAMILY_FEEDBACK_CAMPAIGN_READ',
      'FAMILY_FEEDBACK_CAMPAIGN_MANAGE',
      'FAMILY_FEEDBACK_PUBLISH',
    ],
  ),
  events(
    'R086',
    WorkspaceModule.school,
    'Incidents scolaires',
    'School incidents',
    Icons.report_outlined,
    ['DISCIPLINE_READ'],
  ),
  classStudents(
    'R013',
    WorkspaceModule.classes,
    'Élèves de la classe',
    'Class roster',
    Icons.groups_outlined,
    ['CLASS_READ', 'STUDENT_READ'],
  ),
  timetable(
    'R029',
    WorkspaceModule.classes,
    'Emploi du temps',
    'Timetable',
    Icons.calendar_view_week_outlined,
    ['TIMETABLE_READ'],
  ),
  teaching(
    'R024',
    WorkspaceModule.classes,
    'Enseignement',
    'Teaching',
    Icons.menu_book_outlined,
    ['ACADEMIC_PROGRAM_READ', 'CLASS_LOGBOOK_READ'],
  ),
  evaluations(
    'R006',
    WorkspaceModule.classes,
    'Évaluations',
    'Assessments',
    Icons.assignment_outlined,
    ['ASSESSMENT_READ', 'ASSESSMENT_MANAGE', 'GRADE_READ', 'GRADE_MANAGE'],
  ),
  attendance(
    'R004',
    WorkspaceModule.classes,
    'Présences',
    'Attendance',
    Icons.how_to_reg_outlined,
    ['ATTENDANCE_READ'],
  ),
  reportCards(
    'R011',
    WorkspaceModule.classes,
    'Bulletins',
    'Report cards',
    Icons.description_outlined,
    ['REPORT_CARD_READ'],
  ),
  fees(
    'R078',
    WorkspaceModule.finance,
    'Frais scolaires',
    'Fees',
    Icons.receipt_long_outlined,
    ['FINANCIAL_CONFIG_READ', 'PAYMENT_READ'],
  ),
  billing(
    'R074',
    WorkspaceModule.finance,
    'Facturation',
    'Billing',
    Icons.request_quote_outlined,
    ['PAYMENT_READ'],
  ),
  payment(
    'R080',
    WorkspaceModule.finance,
    'Paiements',
    'Payments',
    Icons.payments_outlined,
    ['PAYMENT_READ'],
  ),
  schoolProfile(
    'R054',
    WorkspaceModule.configuration,
    'Établissement',
    'School profile',
    Icons.business_outlined,
    ['SCHOOL_LIFECYCLE_MANAGE', 'SCHOOL_STRUCTURE_READ'],
  ),
  schoolPreferences(
    'R082P',
    WorkspaceModule.configuration,
    'Préférences de l’école',
    'School preferences',
    Icons.settings_applications_outlined,
    ['ACCESS_CONTROL_MANAGE'],
  ),
  academic(
    'R035',
    WorkspaceModule.configuration,
    'Calendrier académique',
    'Academic calendar',
    Icons.date_range_outlined,
    ['ACADEMIC_CATALOG_READ', 'ACADEMIC_CATALOG_MANAGE'],
  ),
  periodGrid(
    'R050',
    WorkspaceModule.configuration,
    'Grille horaire',
    'Period grid',
    Icons.view_timeline_outlined,
    ['SCHOOL_STRUCTURE_READ', 'SCHOOL_CONFIGURE'],
  ),
  gradeScales(
    'R039',
    WorkspaceModule.configuration,
    'Échelles de notation',
    'Grading scales',
    Icons.rule_outlined,
    ['GRADE_SCALE_CONFIGURE', 'REPORT_CARD_CONFIGURE'],
  ),
  structure(
    'R056',
    WorkspaceModule.configuration,
    'Structure scolaire',
    'School structure',
    Icons.account_tree_outlined,
    [
      'SCHOOL_CONFIGURE',
      'SCHOOL_STRUCTURE_READ',
      'ACADEMIC_CATALOG_READ',
      'ACADEMIC_CATALOG_MANAGE',
      'REPORT_CARD_CONFIGURE',
    ],
  ),
  notificationTemplates(
    'R041',
    WorkspaceModule.configuration,
    'Modèles de notification',
    'Notification templates',
    Icons.notifications_outlined,
    ['SCHOOL_LIFECYCLE_MANAGE'],
  ),
  notificationLog(
    'R040',
    WorkspaceModule.configuration,
    'Historique des notifications',
    'Notification history',
    Icons.history_outlined,
    ['NOTIFICATION_LOG_READ'],
  ),
  feedbackTemplates(
    'R037',
    WorkspaceModule.configuration,
    'Modèles de questionnaire',
    'Feedback templates',
    Icons.quiz_outlined,
    ['FAMILY_FEEDBACK_CAMPAIGN_READ', 'FAMILY_FEEDBACK_CAMPAIGN_MANAGE'],
  ),
  referenceData(
    'R043',
    WorkspaceModule.configuration,
    'Autres paramètres',
    'Other settings',
    Icons.tune_outlined,
    ['DISCIPLINE_VALIDATE', 'ACADEMIC_CATALOG_READ', 'ACADEMIC_CATALOG_MANAGE'],
  ),
  permissionProfiles(
    'R051',
    WorkspaceModule.configuration,
    'Profils d’accès',
    'Permission profiles',
    Icons.shield_outlined,
    ['ACCESS_CONTROL_READ', 'ACCESS_CONTROL_MANAGE'],
  ),
  tools(
    'R069',
    WorkspaceModule.configuration,
    'Outils',
    'Tools',
    Icons.build_outlined,
    ['STUDENT_CREATE', 'SCHOOL_STRUCTURE_READ', 'FINANCIAL_REPORT_READ'],
  );

  const WorkspaceLink(
    this.id,
    this.module,
    this._fr,
    this._en,
    this.icon,
    this.grants,
  );
  final String id, _fr, _en;
  final WorkspaceModule module;
  final IconData icon;
  final List<String> grants;
  String label(StaffLabels labels) => labels.t(_fr, _en);
  String title(BuildContext context) => label(context.labels);
  WorkspaceRoute get route => WorkspaceNavigation._entries[id]!;
  bool allows(bool Function(String) can) => route.allows(can);

  Uri uri({String? classId}) {
    if (module != WorkspaceModule.classes) return Uri(path: route.pattern);
    if (!_classSelected(classId)) throw ArgumentError.value(classId, 'classId');
    return Uri(
      pathSegments: ['', 'classes', classId!, route.pattern.split('/').last],
    );
  }
}

bool _classSelected(String? id) =>
    id != null && id.trim().isNotEmpty && id != '.' && id != '..';

/// A direct address may need a stricter grant than its menu parent.
/// External routes belong to admission, account recovery or development.
/// Passing the shell check never grants access to a record or mutation.
class WorkspaceRoute {
  const WorkspaceRoute(
    this.id,
    this.pattern,
    WorkspaceLink parent, [
    this._override,
  ]) : link = parent,
       _section = null;
  const WorkspaceRoute.section(
    this.id,
    this.pattern,
    WorkspaceModule section, [
    this._override,
  ]) : link = null,
       _section = section;
  const WorkspaceRoute.external(this.id, this.pattern)
    : link = null,
      _section = null,
      _override = null;
  final String id, pattern;
  final WorkspaceLink? link;
  final WorkspaceModule? _section;
  final List<String>? _override;
  WorkspaceModule? get module => link?.module ?? _section;
  bool get isWorkspace => module != null;
  List<String> get grants => _override ?? link?.grants ?? const [];
  bool allows(bool Function(String) can) =>
      isWorkspace &&
      can('WORKSPACE_ACCESS') &&
      (grants.isEmpty || grants.any(can));
}

/// Exact milestone addresses. A new route can be recognized before its UI is
/// available. Add its entry to [enabledLinks] only when the page is wired.
abstract final class WorkspaceNavigation {
  static const enabledLinks = <WorkspaceLink>{
    WorkspaceLink.dashboard,
    WorkspaceLink.personalInbox,
    WorkspaceLink.students,
    WorkspaceLink.guardians,
    WorkspaceLink.staff,
    WorkspaceLink.teachers,
    WorkspaceLink.announcements,
    WorkspaceLink.fees,
    WorkspaceLink.billing,
    WorkspaceLink.schoolMessages,
    WorkspaceLink.familyFeedback,
    WorkspaceLink.classStudents,
    WorkspaceLink.teaching,
    WorkspaceLink.events,
    WorkspaceLink.payment,
    WorkspaceLink.attendance,
    WorkspaceLink.evaluations,
    WorkspaceLink.timetable,
    WorkspaceLink.calendar,
    WorkspaceLink.tools,
    WorkspaceLink.reportCards,
    WorkspaceLink.corrections,
    WorkspaceLink.schoolProfile,
    WorkspaceLink.schoolPreferences,
    WorkspaceLink.academic,
    WorkspaceLink.permissionProfiles,
    WorkspaceLink.referenceData,
    WorkspaceLink.notificationTemplates,
    WorkspaceLink.notificationLog,
    WorkspaceLink.feedbackTemplates,
    WorkspaceLink.gradeScales,
    WorkspaceLink.periodGrid,
    WorkspaceLink.structure,
  };

  // The shell gate and the catalog-specific grants have different scopes.
  // Keep source order even when more than one catalog is allowed.
  static Iterable<String> catalogs(bool Function(String) can) sync* {
    if (!WorkspaceLink.referenceData.allows(can)) return;
    final academic =
        can('ACADEMIC_CATALOG_READ') || can('ACADEMIC_CATALOG_MANAGE');
    if (academic) {
      yield 'R044';
      yield 'R047';
    }
    if (academic || can('STAFF_READ') || can('STAFF_MANAGE')) yield 'R048';
    if (can('DISCIPLINE_VALIDATE')) yield 'R045';
    if (academic) yield 'R049';
  }

  static Uri? otherSettings(Uri address, bool Function(String) can) {
    if (resolve(address)?.id != 'R043') return null;
    final first = catalogs(can).firstOrNull;
    return first == null
        ? null
        : address.replace(path: _entries[first]!.pattern);
  }

  static List<WorkspaceLink> visible(
    bool Function(String) can, {
    String? classId,
    bool dailyAttendance = false,
    Set<WorkspaceLink> enabled = enabledLinks,
  }) => [
    for (final link in WorkspaceLink.values)
      if (enabled.contains(link) &&
          (link.module != WorkspaceModule.classes || _classSelected(classId)) &&
          (link != WorkspaceLink.attendance || dailyAttendance) &&
          link.allows(can))
        link,
  ];

  static final _entries = {for (final route in routes) route.id: route};
  static final _literal = {
    for (final route in routes)
      if (!route.pattern.contains('[')) route.pattern: route,
  };
  static final _patterns = [
    for (final route in routes)
      if (route.pattern.contains('['))
        (route: route, parts: route.pattern.substring(1).split('/')),
  ];

  static WorkspaceRoute? resolve(Uri uri) {
    if (uri.hasAuthority || uri.hasScheme || !uri.path.startsWith('/')) {
      return null;
    }
    final path = uri.path;
    final literal =
        _literal[path.length > 1 && path.endsWith('/')
            ? path.substring(0, path.length - 1)
            : path];
    if (literal != null) return literal;
    final parts = uri.pathSegments.toList();
    if (parts.isNotEmpty && parts.last.isEmpty) parts.removeLast();
    if (parts.any((segment) => segment.trim().isEmpty)) return null;
    for (final pattern in _patterns) {
      final expected = pattern.parts;
      final rest = expected.last.startsWith('[...');
      final requiredLength = rest ? expected.length - 1 : expected.length;
      if (parts.length < requiredLength ||
          (!rest && parts.length != requiredLength)) {
        continue;
      }
      var matches = true;
      for (var i = 0; i < requiredLength; i++) {
        if (!expected[i].startsWith('[') && expected[i] != parts[i]) {
          matches = false;
          break;
        }
      }
      if (matches) return pattern.route;
    }
    return null;
  }

  static const schoolOwnership = WorkspaceRoute.section(
    'R082O',
    '/account/school-ownership',
    WorkspaceModule.school,
    ['ACCESS_CONTROL_MANAGE'],
  );

  // Keep this explicit table in sync with tracker/plan.txt. The tests verify
  // each milestone and exercise link and direct-route grants independently.
  // dart format off
  static const routes=<WorkspaceRoute>[
    WorkspaceRoute.external('R122', '/'),
    WorkspaceRoute.external('R123', '/__design'),
    WorkspaceRoute.external('R125', '/account_linking/[role]/[token]'),
    WorkspaceRoute('R001', '/account/inbox', WorkspaceLink.personalInbox),
    WorkspaceRoute('R001D', '/account/inbox/[id]', WorkspaceLink.personalInbox),
    WorkspaceRoute.section('R002', '/account/notifications', WorkspaceModule.inbox),
    WorkspaceRoute.external('R124', '/account/security'),
    WorkspaceRoute.section('R003', '/classes/[classId]', WorkspaceModule.classes),
    WorkspaceRoute('R004', '/classes/[classId]/attendance', WorkspaceLink.attendance),
    WorkspaceRoute('R005', '/classes/[classId]/attendance/[id]', WorkspaceLink.attendance),
    WorkspaceRoute('R006', '/classes/[classId]/evaluations', WorkspaceLink.evaluations),
    WorkspaceRoute('R007', '/classes/[classId]/evaluations/[id]', WorkspaceLink.evaluations),
    WorkspaceRoute('R008', '/classes/[classId]/evaluations/[id]/details', WorkspaceLink.evaluations),
    WorkspaceRoute('R009', '/classes/[classId]/evaluations/[id]/grading', WorkspaceLink.evaluations),
    WorkspaceRoute.section('R010', '/classes/[classId]/homework', WorkspaceModule.classes),
    WorkspaceRoute.section('R010D', '/classes/[classId]/homework/[id]', WorkspaceModule.classes),
    WorkspaceRoute('R011', '/classes/[classId]/report-cards', WorkspaceLink.reportCards),
    WorkspaceRoute('R012', '/classes/[classId]/report-cards/[id]', WorkspaceLink.reportCards),
    WorkspaceRoute('R013', '/classes/[classId]/students', WorkspaceLink.classStudents),
    WorkspaceRoute('R014', '/classes/[classId]/students/[id]', WorkspaceLink.classStudents),
    WorkspaceRoute('R015', '/classes/[classId]/students/[id]/attendance', WorkspaceLink.classStudents),
    WorkspaceRoute('R016', '/classes/[classId]/students/[id]/documents', WorkspaceLink.classStudents),
    WorkspaceRoute('R017', '/classes/[classId]/students/[id]/enrollments', WorkspaceLink.classStudents),
    WorkspaceRoute('R018', '/classes/[classId]/students/[id]/finances', WorkspaceLink.classStudents),
    WorkspaceRoute('R019', '/classes/[classId]/students/[id]/grades', WorkspaceLink.classStudents),
    WorkspaceRoute('R020', '/classes/[classId]/students/[id]/incidents', WorkspaceLink.classStudents),
    WorkspaceRoute('R021', '/classes/[classId]/students/[id]/profile', WorkspaceLink.classStudents),
    WorkspaceRoute('R022', '/classes/[classId]/students/[id]/report-card', WorkspaceLink.classStudents),
    WorkspaceRoute.section('R023', '/classes/[classId]/subjects', WorkspaceModule.classes),
    WorkspaceRoute.section('R023D', '/classes/[classId]/subjects/[id]', WorkspaceModule.classes),
    WorkspaceRoute('R024', '/classes/[classId]/teaching', WorkspaceLink.teaching),
    WorkspaceRoute('R025', '/classes/[classId]/teaching/[id]', WorkspaceLink.teaching),
    WorkspaceRoute('R026', '/classes/[classId]/teaching/[id]/logbook', WorkspaceLink.teaching),
    WorkspaceRoute('R027', '/classes/[classId]/teaching/[id]/progression', WorkspaceLink.teaching),
    WorkspaceRoute('R028', '/classes/[classId]/teaching/[id]/students', WorkspaceLink.teaching),
    WorkspaceRoute('R029', '/classes/[classId]/timetable', WorkspaceLink.timetable),
    WorkspaceRoute('R030', '/classes/[classId]/timetable/[id]', WorkspaceLink.timetable),
    WorkspaceRoute('R031', '/classes/[classId]/timetable/[id]/attendance', WorkspaceLink.timetable),
    WorkspaceRoute('R032', '/classes/[classId]/timetable/[id]/details', WorkspaceLink.timetable),
    WorkspaceRoute('R033', '/classes/[classId]/timetable/[id]/logbook', WorkspaceLink.timetable),
    WorkspaceRoute.section('R034', '/configuration', WorkspaceModule.configuration),
    WorkspaceRoute('R035', '/configuration/academic', WorkspaceLink.academic),
    WorkspaceRoute.section('R036', '/configuration/classes/[...path]', WorkspaceModule.configuration),
    WorkspaceRoute('R037', '/configuration/family-feedback-templates', WorkspaceLink.feedbackTemplates),
    WorkspaceRoute.section('R038', '/configuration/grade-levels/[...path]', WorkspaceModule.configuration),
    WorkspaceRoute('R039', '/configuration/grade-scales', WorkspaceLink.gradeScales),
    WorkspaceRoute('R040', '/configuration/notification-log', WorkspaceLink.notificationLog),
    WorkspaceRoute('R040D', '/configuration/notification-log/[id]', WorkspaceLink.notificationLog),
    WorkspaceRoute('R041', '/configuration/notifications', WorkspaceLink.notificationTemplates),
    WorkspaceRoute('R042', '/configuration/notifications/[id]', WorkspaceLink.notificationTemplates),
    WorkspaceRoute('R043', '/configuration/other', WorkspaceLink.referenceData),
    WorkspaceRoute('R044', '/configuration/other/academic-disciplines', WorkspaceLink.referenceData),
    WorkspaceRoute('R045', '/configuration/other/discipline', WorkspaceLink.referenceData),
    WorkspaceRoute('R046', '/configuration/other/grade-scales', WorkspaceLink.gradeScales),
    WorkspaceRoute('R047', '/configuration/other/placement-statuses', WorkspaceLink.referenceData),
    WorkspaceRoute('R048', '/configuration/other/staff-roles', WorkspaceLink.referenceData),
    WorkspaceRoute('R049', '/configuration/other/subject-categories', WorkspaceLink.referenceData),
    WorkspaceRoute('R050', '/configuration/period-grid', WorkspaceLink.periodGrid),
    WorkspaceRoute('R051', '/configuration/permission-profiles', WorkspaceLink.permissionProfiles),
    WorkspaceRoute('R051D', '/configuration/permission-profiles/[id]', WorkspaceLink.permissionProfiles),
    WorkspaceRoute.section('R052', '/configuration/report-cards', WorkspaceModule.configuration, ['REPORT_CARD_CONFIGURE']),
    WorkspaceRoute.section('R052D', '/configuration/report-cards/[id]', WorkspaceModule.configuration, ['REPORT_CARD_CONFIGURE']),
    WorkspaceRoute.section('R053', '/configuration/roles', WorkspaceModule.configuration),
    WorkspaceRoute.section('R053D', '/configuration/roles/[role]', WorkspaceModule.configuration),
    WorkspaceRoute('R054', '/configuration/school', WorkspaceLink.schoolProfile),
    WorkspaceRoute.section('R055', '/configuration/staff', WorkspaceModule.configuration),
    WorkspaceRoute.section('R055D', '/configuration/staff/[id]', WorkspaceModule.configuration),
    WorkspaceRoute('R056', '/configuration/structure', WorkspaceLink.structure),
    WorkspaceRoute('R057', '/configuration/structure/classes', WorkspaceLink.structure),
    WorkspaceRoute('R058', '/configuration/structure/classes/[id]', WorkspaceLink.structure),
    WorkspaceRoute('R059', '/configuration/structure/classes/[id]/assignments', WorkspaceLink.structure),
    WorkspaceRoute('R060', '/configuration/structure/classes/[id]/profile', WorkspaceLink.structure),
    WorkspaceRoute('R061', '/configuration/structure/details', WorkspaceLink.structure),
    WorkspaceRoute('R062', '/configuration/structure/details/report-cards/[...rest]', WorkspaceLink.structure, ['REPORT_CARD_CONFIGURE']),
    WorkspaceRoute('R063', '/configuration/structure/subjects', WorkspaceLink.structure),
    WorkspaceRoute('R064', '/configuration/structure/subjects/[id]', WorkspaceLink.structure),
    WorkspaceRoute('R065', '/configuration/structure/subjects/[id]/logbook', WorkspaceLink.structure),
    WorkspaceRoute('R066', '/configuration/structure/subjects/[id]/progression', WorkspaceLink.structure),
    WorkspaceRoute('R067', '/configuration/structure/subjects/level', WorkspaceLink.structure),
    WorkspaceRoute('R067D', '/configuration/structure/subjects/level/[level]', WorkspaceLink.structure),
    WorkspaceRoute.section('R068', '/configuration/subjects/[...path]', WorkspaceModule.configuration),
    WorkspaceRoute('R069', '/configuration/tools', WorkspaceLink.tools),
    WorkspaceRoute('R070', '/configuration/tools/finance-checks', WorkspaceLink.tools, ['FINANCIAL_REPORT_READ']),
    WorkspaceRoute('R071', '/configuration/tools/teacher-assignments', WorkspaceLink.tools),
    WorkspaceRoute('R072', '/dashboard', WorkspaceLink.dashboard),
    WorkspaceRoute.section('R073', '/finance', WorkspaceModule.finance),
    WorkspaceRoute('R074', '/finance/billing', WorkspaceLink.billing),
    WorkspaceRoute('R075', '/finance/billing/[id]', WorkspaceLink.billing),
    WorkspaceRoute('R076', '/finance/billing/[id]/history', WorkspaceLink.billing),
    WorkspaceRoute('R077', '/finance/billing/[id]/payments', WorkspaceLink.billing),
    WorkspaceRoute('R078', '/finance/fees', WorkspaceLink.fees),
    WorkspaceRoute('R079', '/finance/fees/[feeId]', WorkspaceLink.fees),
    WorkspaceRoute('R080', '/finance/payment', WorkspaceLink.payment),
    WorkspaceRoute.section('R081', '/finance/reconciliation', WorkspaceModule.finance, ['FINANCIAL_REPORT_READ']),
    WorkspaceRoute.external('R126', '/invite'),
    WorkspaceRoute.external('R127', '/invite/[role]/[token]'),
    WorkspaceRoute.external('R128', '/login'),
    WorkspaceRoute.external('R129', '/login/demo'),
    WorkspaceRoute.external('R130', '/onboarding'),
    WorkspaceRoute.section('R082', '/school/administration', WorkspaceModule.school, ['ACCESS_CONTROL_MANAGE']),
    WorkspaceRoute('R082P', '/configuration/school-preferences', WorkspaceLink.schoolPreferences),
    schoolOwnership,
    WorkspaceRoute('R083', '/school/announcements', WorkspaceLink.announcements),
    WorkspaceRoute('R083D', '/school/announcements/[id]', WorkspaceLink.announcements),
    WorkspaceRoute('R084', '/school/calendar', WorkspaceLink.calendar),
    WorkspaceRoute('R085', '/school/corrections', WorkspaceLink.corrections),
    WorkspaceRoute('R086', '/school/events', WorkspaceLink.events),
    WorkspaceRoute('R086D', '/school/events/[id]', WorkspaceLink.events),
    WorkspaceRoute('R087', '/school/family-feedback', WorkspaceLink.familyFeedback),
    WorkspaceRoute('R088', '/school/family-feedback/[id]', WorkspaceLink.familyFeedback),
    WorkspaceRoute('R089', '/school/family-feedback/[id]/audience', WorkspaceLink.familyFeedback),
    WorkspaceRoute('R090', '/school/family-feedback/[id]/moderation', WorkspaceLink.familyFeedback),
    WorkspaceRoute('R091', '/school/family-feedback/[id]/results', WorkspaceLink.familyFeedback),
    WorkspaceRoute('R092', '/school/family-feedback/[id]/setup', WorkspaceLink.familyFeedback),
    WorkspaceRoute('R093', '/school/guardians', WorkspaceLink.guardians),
    WorkspaceRoute('R094', '/school/guardians/[id]', WorkspaceLink.guardians),
    WorkspaceRoute.section('R095', '/school/marks-review', WorkspaceModule.school),
    WorkspaceRoute('R096', '/school/messages', WorkspaceLink.schoolMessages),
    WorkspaceRoute('R096D', '/school/messages/[id]', WorkspaceLink.schoolMessages),
    WorkspaceRoute('R097', '/school/staff', WorkspaceLink.staff),
    WorkspaceRoute('R098', '/school/staff/[id]', WorkspaceLink.staff),
    WorkspaceRoute('R099', '/school/staff/[id]/assignments', WorkspaceLink.staff),
    WorkspaceRoute('R100', '/school/staff/[id]/permissions', WorkspaceLink.staff),
    WorkspaceRoute('R101', '/school/staff/[id]/profile', WorkspaceLink.staff),
    WorkspaceRoute('R102', '/school/students', WorkspaceLink.students),
    WorkspaceRoute('R103', '/school/students/[id]', WorkspaceLink.students),
    WorkspaceRoute('R104', '/school/students/[id]/attendance', WorkspaceLink.students),
    WorkspaceRoute('R105', '/school/students/[id]/documents', WorkspaceLink.students),
    WorkspaceRoute('R106', '/school/students/[id]/enrollments', WorkspaceLink.students),
    WorkspaceRoute('R107', '/school/students/[id]/finances', WorkspaceLink.students),
    WorkspaceRoute('R108', '/school/students/[id]/grades', WorkspaceLink.students),
    WorkspaceRoute('R109', '/school/students/[id]/incidents', WorkspaceLink.students),
    WorkspaceRoute('R110', '/school/students/[id]/profile', WorkspaceLink.students),
    WorkspaceRoute('R111', '/school/students/[id]/report-card', WorkspaceLink.students),
    WorkspaceRoute.section('R112', '/school/teacher-assignments', WorkspaceModule.school),
    WorkspaceRoute('R113', '/school/teachers', WorkspaceLink.teachers),
    WorkspaceRoute('R114', '/school/teachers/[id]', WorkspaceLink.teachers),
    WorkspaceRoute('R115', '/school/teachers/[id]/assignments', WorkspaceLink.teachers),
    WorkspaceRoute('R116', '/school/teachers/[id]/availability', WorkspaceLink.teachers),
    WorkspaceRoute('R117', '/school/teachers/[id]/documents', WorkspaceLink.teachers),
    WorkspaceRoute('R118', '/school/teachers/[id]/evaluations', WorkspaceLink.teachers),
    WorkspaceRoute('R119', '/school/teachers/[id]/family-feedback', WorkspaceLink.teachers),
    WorkspaceRoute('R120', '/school/teachers/[id]/profile', WorkspaceLink.teachers),
    WorkspaceRoute('R121', '/school/teachers/[id]/timetable', WorkspaceLink.teachers),
    WorkspaceRoute.external('R131', '/support'),
  ];
  // dart format on
}
