import 'package:flutter/material.dart';

import '../core/workspace.dart';
import '../features/tools/import_kind.dart';

typedef Copy = (String en, String fr);

enum Section {
  day(('', '')),
  people(('People', 'Personnes')),
  life(('School life', 'Vie scolaire')),
  money(('Money', 'Finances')),
  talk(('Exchanges', 'Échanges')),
  school(('School', 'Établissement'));

  const Section(this.label);
  final Copy label;
}

/// Every place in the navigation. People see only what their rights open.
///
/// Set-up holds what a school changes a few times a year, so the daily work
/// keeps a short list.
enum Place {
  today('/dashboard', Icons.wb_sunny_outlined, ('Today', 'Aujourd’hui'), Section.day, []),
  classes(
    '/classes',
    Icons.meeting_room_outlined,
    ('Classes', 'Classes'),
    Section.day,
    [
      'CLASS_READ',
      'STUDENT_READ',
      'TIMETABLE_READ',
      'ACADEMIC_PROGRAM_READ',
      'CLASS_LOGBOOK_READ',
      'ASSESSMENT_READ',
      'ASSESSMENT_MANAGE',
      'GRADE_READ',
      'GRADE_MANAGE',
      'ATTENDANCE_READ',
      'REPORT_CARD_READ',
    ],
  ),
  students(
    '/school/students',
    Icons.school_outlined,
    ('Students', 'Élèves'),
    Section.people,
    ['STUDENT_READ'],
  ),
  guardians(
    '/school/guardians',
    Icons.family_restroom_outlined,
    ('Guardians', 'Responsables'),
    Section.people,
    ['PARENT_READ'],
  ),
  teachers(
    '/school/teachers',
    Icons.co_present_outlined,
    ('Teachers', 'Enseignants'),
    Section.people,
    ['STAFF_READ'],
  ),
  staff(
    '/school/staff',
    Icons.badge_outlined,
    ('Staff', 'Personnel'),
    Section.people,
    ['STAFF_READ'],
  ),
  corrections(
    '/school/corrections',
    Icons.fact_check_outlined,
    ('To review', 'À valider'),
    Section.life,
    [
      'GRADE_VALIDATE',
      'ATTENDANCE_VALIDATE',
      'CLASS_LOGBOOK_VALIDATE',
      'DISCIPLINE_VALIDATE',
      'REPORT_CARD_REVIEW_COMMENTS',
      'REPORT_CARD_PUBLISH',
    ],
  ),
  incidents(
    '/school/events',
    Icons.report_outlined,
    ('Incidents', 'Incidents'),
    Section.life,
    ['DISCIPLINE_READ'],
  ),
  calendar(
    '/school/calendar',
    Icons.calendar_month_outlined,
    ('Calendar', 'Calendrier'),
    Section.life,
    ['TIMETABLE_READ'],
  ),
  billing(
    '/finance/billing',
    Icons.request_quote_outlined,
    ('Billing', 'Facturation'),
    Section.money,
    ['PAYMENT_READ'],
  ),
  payments(
    '/finance/payment',
    Icons.payments_outlined,
    ('Payments', 'Paiements'),
    Section.money,
    ['PAYMENT_READ'],
  ),
  fees(
    '/finance/fees',
    Icons.receipt_long_outlined,
    ('Fees', 'Frais scolaires'),
    Section.money,
    ['FINANCIAL_CONFIG_READ', 'PAYMENT_READ'],
  ),
  inbox(
    '/account/inbox',
    Icons.inbox_outlined,
    ('My inbox', 'Ma boîte'),
    Section.talk,
    ['PERSONAL_COMMUNICATIONS_READ'],
  ),
  messages(
    '/school/messages',
    Icons.forum_outlined,
    ('Conversations', 'Conversations'),
    Section.talk,
    ['SCHOOL_MESSAGES_READ', 'TEACHER_MESSAGES_REVIEW'],
  ),
  announcements(
    '/school/announcements',
    Icons.campaign_outlined,
    ('Announcements', 'Annonces'),
    Section.talk,
    [],
  ),
  feedback(
    '/school/family-feedback',
    Icons.rate_review_outlined,
    ('Family feedback', 'Avis des familles'),
    Section.talk,
    ['FAMILY_FEEDBACK_CAMPAIGN_READ', 'FAMILY_FEEDBACK_CAMPAIGN_MANAGE', 'FAMILY_FEEDBACK_PUBLISH'],
  ),
  setup('/configuration', Icons.tune_outlined, ('Set-up', 'Configuration'), Section.school, []),
  imports(
    '/configuration/tools/imports',
    Icons.upload_file_outlined,
    ('Imports', 'Imports'),
    Section.school,
    [
      'STUDENT_CREATE',
      'STUDENT_MANAGE',
      'PARENT_MANAGE',
      'STAFF_MANAGE',
      'ACCESS_CONTROL_MANAGE',
      'ACADEMIC_CATALOG_MANAGE',
      'ACADEMIC_PROGRAM_MANAGE',
      'SCHOOL_CONFIGURE',
      'PAYMENT_RECORD',
    ],
  ),
  planner(
    '/configuration/tools/timetables',
    Icons.view_timeline_outlined,
    ('Make timetables', 'Créer les emplois du temps'),
    Section.school,
    ['TIMETABLE_MANAGE'],
  );

  const Place(this.path, this.icon, this.label, this.section, this.permissions);

  final String path;
  final IconData icon;
  final Copy label;
  final Section section;

  /// Any one of these opens the place. None means everyone.
  final List<String> permissions;

  bool opens(bool Function(String permission) can) =>
      this == setup ? Setup.values.any((page) => page.opens(can)) : _any(permissions, can);

  /// The same for one person at one school. Importing needs a right over the
  /// whole school, and lessons are placed in a year.
  bool shows(Workspace work) => switch (this) {
    imports => ImportKind.allowedFor(work).isNotEmpty,
    planner => opens(work.can) && work.yearId != null,
    _ => opens(work.can),
  };

  /// The place an address belongs to. The longest path wins.
  static Place? of(String path) => path.startsWith('/finance/checks')
      ? billing
      : values
            .where((place) => path == place.path || path.startsWith('${place.path}/'))
            .fold<Place?>(
              null,
              (best, p) => best == null || p.path.length > best.path.length ? p : best,
            );
}

bool _any(List<String> permissions, bool Function(String) can) =>
    permissions.isEmpty || permissions.any(can);

enum SetupGroup {
  school(('The school', 'L’établissement')),
  year(('School year', 'Année scolaire')),
  structure(('Classes and subjects', 'Classes et matières')),
  team(('Staff access', 'Accès du personnel')),
  families(('Families', 'Familles')),
  lists(('Reference lists', 'Listes de référence'));

  const SetupGroup(this.label);
  final Copy label;
}

/// The pages behind Set-up, in the order a school prepares its year. What is
/// rarely touched comes last.
enum Setup {
  profile(
    '/configuration/school',
    Icons.business_outlined,
    ('School profile', 'Fiche de l’école'),
    ('Name, address, currency, logo and signatures', 'Nom, adresse, devise, logo et signatures'),
    SetupGroup.school,
    ['SCHOOL_LIFECYCLE_MANAGE', 'SCHOOL_STRUCTURE_READ'],
  ),
  preferences(
    '/configuration/school-preferences',
    Icons.settings_applications_outlined,
    ('Preferences and ownership', 'Préférences et propriété'),
    (
      'Language, notifications, who owns the school',
      'Langue, notifications, propriétaire de l’école',
    ),
    SetupGroup.school,
    ['ACCESS_CONTROL_MANAGE'],
  ),
  academic(
    '/configuration/academic',
    Icons.date_range_outlined,
    ('School years', 'Années scolaires'),
    ('Years, terms and their dates', 'Années, périodes et leurs dates'),
    SetupGroup.year,
    ['ACADEMIC_CATALOG_READ', 'ACADEMIC_CATALOG_MANAGE'],
  ),
  grid(
    '/configuration/period-grid',
    Icons.view_timeline_outlined,
    ('Weekly grid', 'Grille horaire'),
    ('Teaching hours and breaks of each day', 'Heures de cours et pauses de chaque jour'),
    SetupGroup.year,
    ['SCHOOL_STRUCTURE_READ', 'SCHOOL_CONFIGURE'],
  ),
  levels(
    '/configuration/structure/details',
    Icons.stairs_outlined,
    ('Grade levels', 'Niveaux'),
    ('Levels and how each one is graded', 'Niveaux et barème de notation de chacun'),
    SetupGroup.structure,
    _structure,
  ),
  scales(
    '/configuration/grade-scales',
    Icons.rule_outlined,
    ('Grading scales', 'Barèmes'),
    ('Mark ranges and what they mean', 'Intervalles de notes et leurs mentions'),
    SetupGroup.structure,
    ['GRADE_SCALE_CONFIGURE', 'REPORT_CARD_CONFIGURE'],
  ),
  classes(
    '/configuration/structure/classes',
    Icons.meeting_room_outlined,
    ('Classes', 'Classes'),
    ('Capacity, attendance mode, people in charge', 'Capacité, appel, personnes responsables'),
    SetupGroup.structure,
    _structure,
  ),
  subjects(
    '/configuration/structure/subjects',
    Icons.menu_book_outlined,
    ('Subjects and report cards', 'Matières et bulletins'),
    ('Subjects per level, chapters, report sections', 'Matières par niveau, chapitres, rubriques'),
    SetupGroup.structure,
    _structure,
  ),
  access(
    '/configuration/permission-profiles',
    Icons.shield_outlined,
    ('Access profiles', 'Profils d’accès'),
    ('Sets of rights given to staff', 'Ensembles de droits accordés au personnel'),
    SetupGroup.team,
    ['ACCESS_CONTROL_READ', 'ACCESS_CONTROL_MANAGE'],
  ),
  notifications(
    '/configuration/notifications',
    Icons.notifications_outlined,
    ('Notifications', 'Notifications'),
    ('What families receive, when and how', 'Ce que reçoivent les familles, quand et comment'),
    SetupGroup.families,
    ['SCHOOL_LIFECYCLE_MANAGE'],
  ),
  log(
    '/configuration/notification-log',
    Icons.history_outlined,
    ('Sent notifications', 'Notifications envoyées'),
    ('What was sent and whether it arrived', 'Ce qui est parti et ce qui est arrivé'),
    SetupGroup.families,
    ['NOTIFICATION_LOG_READ'],
  ),
  questionnaires(
    '/configuration/family-feedback-templates',
    Icons.quiz_outlined,
    ('Family questionnaires', 'Questionnaires des familles'),
    ('Questions reused by feedback campaigns', 'Questions reprises par les campagnes'),
    SetupGroup.families,
    ['FAMILY_FEEDBACK_CAMPAIGN_READ', 'FAMILY_FEEDBACK_CAMPAIGN_MANAGE'],
  ),
  disciplines(
    '/configuration/other/academic-disciplines',
    Icons.category_outlined,
    ('Academic disciplines', 'Disciplines'),
    ('The families subjects belong to', 'Les familles de matières'),
    SetupGroup.lists,
    _catalog,
  ),
  categories(
    '/configuration/other/subject-categories',
    Icons.label_outline,
    ('Subject categories', 'Catégories de matières'),
    ('How subjects are grouped', 'Le regroupement des matières'),
    SetupGroup.lists,
    _catalog,
  ),
  placements(
    '/configuration/other/placement-statuses',
    Icons.how_to_reg_outlined,
    ('Placement statuses', 'Statuts d’affectation'),
    ('How a student joins a class', 'La situation d’un élève dans une classe'),
    SetupGroup.lists,
    _catalog,
  ),
  measures(
    '/configuration/other/discipline',
    Icons.gavel_outlined,
    ('Rewards and sanctions', 'Récompenses et sanctions'),
    ('Measures available after an incident', 'Mesures possibles après un incident'),
    SetupGroup.lists,
    ['DISCIPLINE_VALIDATE'],
  ),
  roles(
    '/configuration/other/staff-roles',
    Icons.work_outline,
    ('Job titles', 'Fonctions'),
    ('What each person does, without giving rights', 'Le métier de chacun, sans droit associé'),
    SetupGroup.lists,
    ['ACADEMIC_CATALOG_READ', 'ACADEMIC_CATALOG_MANAGE', 'STAFF_READ', 'STAFF_MANAGE'],
  );

  const Setup(this.path, this.icon, this.label, this.detail, this.group, this.permissions);

  final String path;
  final IconData icon;
  final Copy label, detail;
  final SetupGroup group;
  final List<String> permissions;

  static const _catalog = ['ACADEMIC_CATALOG_READ', 'ACADEMIC_CATALOG_MANAGE'];
  static const _structure = [
    'SCHOOL_CONFIGURE',
    'SCHOOL_STRUCTURE_READ',
    'ACADEMIC_CATALOG_READ',
    'ACADEMIC_CATALOG_MANAGE',
    'REPORT_CARD_CONFIGURE',
  ];

  bool opens(bool Function(String permission) can) => _any(permissions, can);

  static Setup? of(String path) =>
      values.where((page) => path == page.path || path.startsWith('${page.path}/')).firstOrNull;
}

/// The sections of one class, in the order of a school day.
enum ClassTab {
  students(
    'students',
    Icons.groups_outlined,
    ('Students', 'Élèves'),
    ['CLASS_READ', 'STUDENT_READ'],
  ),
  timetable(
    'timetable',
    Icons.calendar_view_week_outlined,
    ('Timetable', 'Emploi du temps'),
    ['TIMETABLE_READ'],
  ),
  attendance(
    'attendance',
    Icons.how_to_reg_outlined,
    ('Attendance', 'Présences'),
    ['ATTENDANCE_READ'],
  ),
  evaluations(
    'evaluations',
    Icons.assignment_outlined,
    ('Assessments', 'Évaluations'),
    ['ASSESSMENT_READ', 'ASSESSMENT_MANAGE', 'GRADE_READ', 'GRADE_MANAGE'],
  ),
  teaching(
    'teaching',
    Icons.menu_book_outlined,
    ('Teaching', 'Enseignement'),
    ['ACADEMIC_PROGRAM_READ', 'CLASS_LOGBOOK_READ'],
  ),
  reports(
    'report-cards',
    Icons.description_outlined,
    ('Report cards', 'Bulletins'),
    ['REPORT_CARD_READ'],
  );

  const ClassTab(this.path, this.icon, this.label, this.permissions);
  final String path;
  final IconData icon;
  final Copy label;
  final List<String> permissions;

  bool opens(bool Function(String permission) can) => _any(permissions, can);
}

/// Old addresses, still found in bookmarks and messages. They open the page
/// that replaced them and keep the record and filters they named.
String? legacyRedirect(Uri uri) {
  final target = _translate(uri);
  if (target == null || !uri.hasFragment) return target;
  return Uri.parse(target).replace(fragment: uri.fragment).toString();
}

String? _translate(Uri uri) {
  final s = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  final query = uri.queryParameters;
  String to(String path, [Map<String, String> more = const {}]) {
    final kept = {...query, ...more}..remove('modal');
    return Uri(path: path, queryParameters: kept.isEmpty ? null : kept).toString();
  }

  String level(String? id) => to('/configuration/structure/subjects', {'level': ?id});
  String join(List<String> parts) =>
      parts.isEmpty ? '' : '/${parts.map(Uri.encodeComponent).join('/')}';

  switch (s) {
    case []:
      return to('/dashboard');
    case ['configuration', 'structure']:
      return to('/configuration/structure/details');
    case ['configuration', 'grade-levels', ...final tail]:
      return to('/configuration/structure/details', {if (tail.isNotEmpty) 'id': tail.first});
    case ['configuration', 'classes', ...final tail]:
      return to('/configuration/structure/classes${join(tail)}');
    case ['configuration', 'report-cards', ...] ||
        ['configuration', 'structure', 'details', 'report-cards', ...]:
      return level(query['gradeLevel']);
    case ['configuration', 'structure', 'subjects', 'level'] ||
        ['configuration', 'subjects', 'level']:
      return level(null);
    case ['configuration', 'structure', 'subjects', 'level', final id] ||
        ['configuration', 'subjects', 'level', final id]:
      return level(id);
    case ['configuration', 'subjects', ...final tail]:
      return to('/configuration/structure/subjects${join(tail)}');
    case ['configuration', 'structure', 'subjects', final id, 'logbook']:
      return to('/configuration/structure/subjects/${Uri.encodeComponent(id)}/progression');
    case ['configuration', 'other']:
      return to('/configuration');
    case ['configuration', 'other', 'grade-scales']:
      return to('/configuration/grade-scales');
    case ['configuration', 'staff', ...final tail]:
      return to('/school/staff${join(tail)}');
    case ['configuration', 'roles', ...final tail]:
      return to('/school/staff${join(tail)}${tail.isEmpty ? '' : '/permissions'}');
    case ['school', 'staff', final id, 'assignments']:
      return to('/school/staff/${Uri.encodeComponent(id)}/permissions');
    case ['school', 'administration'] || ['account', 'school-ownership']:
      return to('/configuration/school-preferences');
    case ['school', 'teacher-assignments'] ||
        ['configuration', 'tools', 'teacher-assignments', ...]:
      return Uri(
        path: '/school/teachers',
        queryParameters: {
          'view': 'assignments',
          for (final key in ['q', 'class', 'teacher'])
            if (query[key]?.trim() case final value?
                when value.isNotEmpty && (key == 'q' || value != 'all'))
              key: value,
        },
      ).toString();
    case ['school', 'students' || 'teachers' || 'staff' || 'guardians', ...] ||
            ['classes', _, 'students', ...]
        when query.containsKey('sortDir') || query.containsKey('photoReview'):
      final kept = {...query};
      if (kept.remove('sortDir') == 'desc') kept['dir'] ??= 'desc';
      if (kept.remove('photoReview') == 'pending' && s.contains('students')) {
        kept['photos'] ??= 'pending';
      }
      return Uri(path: uri.path, queryParameters: kept.isEmpty ? null : kept).toString();
    case ['school', 'corrections'] when query['correction'] != null:
      final kept = {...query}
        ..remove('correction')
        ..remove('action');
      return Uri(
        path: '/school/corrections/${Uri.encodeComponent(query['correction']!)}',
        queryParameters: kept.isEmpty ? null : kept,
      ).toString();
    case ['school', 'marks-review']:
      return to('/school/corrections', {'workflow': 'grades'});
    case ['finance']:
      return to('/finance/billing');
    case ['finance', 'billing' || 'fees', ...] when query['modal'] == 'assign-fee':
      return to(uri.path, {'do': uri.path.startsWith('/finance/fees') ? 'assign' : 'new'});
    case ['finance', 'payment'] when query['modal'] != null:
      final on = query['modalTarget'];
      return switch (query['modal']) {
        'reverse' when on != null => to('/finance/payment/${Uri.encodeComponent(on)}', {
          'do': 'reverse',
        }),
        'refund' => to(uri.path, {'do': 'refund', 'on': ?on}),
        _ => to(uri.path, {'do': 'new', 'on': ?on}),
      };
    case ['school', 'messages', ...] when query['modal'] != null:
      return to(uri.path);
    case ['school', 'announcements' || 'family-feedback', ...] when query['modal'] != null:
      return to(uri.path, {
        'do': switch (query['modal']) {
          'create' => 'new',
          'delete' => 'remove',
          'add-target' || 'remove-target' => 'edit',
          final other => other!,
        },
      });
    case ['configuration', 'tools'] when (query['task'] ?? query['modal']) != null:
      final step = query['taskStep'] ?? query['modalStep'];
      final target = query['taskTarget'] ?? query['modalTarget'];
      return switch (query['task'] ?? query['modal']) {
        'generate-timetable' => '/configuration/tools/timetables',
        'import' when target != null =>
          '/configuration/tools/imports/${Uri.encodeComponent(target)}'
              '${const {'preview', 'execution', 'validate', 'execute'}.contains(step) ? '/rows' : ''}',
        'import' => '/configuration/tools/imports${step == 'history' ? '?view=history' : ''}',
        _ => '/configuration',
      };
    case ['configuration', 'tools']:
      return '/configuration';
    case ['configuration', 'tools', 'finance-checks', ...final tail]:
      return to('/finance/checks${join(tail)}');
    case ['finance', 'reconciliation']:
      return to('/finance/checks');
    case ['classes', final id]:
      return to('/classes/${Uri.encodeComponent(id)}/students');
    case ['classes', final id, 'homework', ...final tail]:
      return to('/classes/${Uri.encodeComponent(id)}/evaluations${join(tail)}', {
        if (tail.isEmpty) 'kind': 'homework',
      });
    case ['classes', final id, 'subjects', ...final tail]:
      return to('/classes/${Uri.encodeComponent(id)}/teaching${join(tail)}');
  }
  if (query['gradeLevel'] case final id? when uri.path.startsWith('/configuration/structure/')) {
    return Uri(
      path: uri.path,
      queryParameters: {...query, uri.path.endsWith('details') ? 'id' : 'level': id}
        ..remove('gradeLevel'),
    ).toString();
  }
  return null;
}
