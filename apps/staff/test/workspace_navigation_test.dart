import 'dart:io';
import 'package:edaya_shared/passwordless.dart' show AppLocalizations;
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Capture of edaya_frontend 1b96db6b canAccessPath queried with each
// nav-catalog grant in isolation. These are shell checks, before record grants.
const _grantGroups = {
  'R054': 'SCHOOL_LIFECYCLE_MANAGE SCHOOL_STRUCTURE_READ',
  'R035': 'ACADEMIC_CATALOG_MANAGE ACADEMIC_CATALOG_READ',
  'R050': 'SCHOOL_CONFIGURE SCHOOL_STRUCTURE_READ',
  'R039 R046': 'GRADE_SCALE_CONFIGURE REPORT_CARD_CONFIGURE',
  'R044 R047 R048 R045 R049 R043':
      'ACADEMIC_CATALOG_MANAGE ACADEMIC_CATALOG_READ DISCIPLINE_VALIDATE',
  'R061 R056 R057 R060 R058 R063 R066 R064 R065 R067 R067D R059':
      'ACADEMIC_CATALOG_MANAGE ACADEMIC_CATALOG_READ REPORT_CARD_CONFIGURE SCHOOL_CONFIGURE SCHOOL_STRUCTURE_READ',
  'R034 R038 R068 R055 R055D R053 R053D R036 R112 R003 R023 R023D R010 R010D R095 R073 R002 R001 R001D R083 R083D R072':
      '',
  'R052 R052D R062': 'REPORT_CARD_CONFIGURE',
  'R051 R051D': 'ACCESS_CONTROL_MANAGE ACCESS_CONTROL_READ',
  'R097 R101 R098 R100 R099 R113 R120 R114 R115 R116 R117 R121 R118 R119':
      'STAFF_READ',
  'R082 R082P R082O': 'ACCESS_CONTROL_MANAGE',
  'R071 R069': 'FINANCIAL_REPORT_READ SCHOOL_STRUCTURE_READ STUDENT_CREATE',
  'R093 R094': 'PARENT_READ',
  'R102 R110 R103 R106 R105 R104 R109 R108 R111 R107': 'STUDENT_READ',
  'R013 R021 R014 R017 R016 R015 R020 R019 R022 R018':
      'CLASS_READ STUDENT_READ',
  'R024 R027 R025 R028 R026': 'ACADEMIC_PROGRAM_READ CLASS_LOGBOOK_READ',
  'R029 R032 R030 R033 R031 R084': 'TIMETABLE_READ',
  'R004 R005': 'ATTENDANCE_READ',
  'R086 R086D': 'DISCIPLINE_READ',
  'R006 R008 R007 R009':
      'ASSESSMENT_MANAGE ASSESSMENT_READ GRADE_MANAGE GRADE_READ',
  'R011 R012': 'REPORT_CARD_READ',
  'R085':
      'ATTENDANCE_VALIDATE CLASS_LOGBOOK_VALIDATE DISCIPLINE_VALIDATE GRADE_VALIDATE REPORT_CARD_PUBLISH REPORT_CARD_REVIEW_COMMENTS',
  'R078 R079': 'FINANCIAL_CONFIG_READ PAYMENT_READ',
  'R074 R075 R080 R077 R076': 'PAYMENT_READ',
  'R070 R081': 'FINANCIAL_REPORT_READ',
  'R041 R042': 'SCHOOL_LIFECYCLE_MANAGE',
  'R040 R040D': 'NOTIFICATION_LOG_READ',
  'R096 R096D': 'SCHOOL_MESSAGES_READ TEACHER_MESSAGES_REVIEW',
  'R037': 'FAMILY_FEEDBACK_CAMPAIGN_MANAGE FAMILY_FEEDBACK_CAMPAIGN_READ',
  'R087 R092 R088 R089 R090 R091':
      'FAMILY_FEEDBACK_CAMPAIGN_MANAGE FAMILY_FEEDBACK_CAMPAIGN_READ FAMILY_FEEDBACK_PUBLISH',
};

void main() {
  const routes = WorkspaceNavigation.routes;
  const resolve = WorkspaceNavigation.resolve;
  const workspace = 'WORKSPACE_ACCESS';
  test('every explicit tracker address resolves to exactly one milestone', () {
    final plan = File('tracker/plan.txt')
        .readAsLinesSync()
        .where((line) => line.startsWith('R'))
        .map((line) => line.split(' | '));

    expect(
      {for (final row in routes) row.id: row.pattern},
      {
        for (final row in plan) row.first: row[1],
        // Staff destinations that replace the tabs of the legacy R082 page.
        'R082P': '/configuration/school-preferences',
        'R082O': '/account/school-ownership',
      },
    );
    for (final route in routes) {
      final path = route.pattern
          .replaceAll(RegExp(r'\[\.\.\.[^\]]+\]'), 'first/last')
          .replaceAll(RegExp(r'\[[^\]]+\]'), 'synthetic');
      expect(
        resolve(Uri.parse('$path?modal=account-profile&modalTab=profile#top')),
        same(route),
        reason: route.id,
      );
    }
    expect(
      resolve(Uri.parse('/configuration/structure/subjects/level/'))?.id,
      'R067',
    );
    expect(
      resolve(Uri.parse('/configuration/structure/details/report-cards'))?.id,
      'R062',
    );
    for (final url in [
      'https://example.test/dashboard',
      '//elsewhere/dashboard',
      'school/students',
      '/school//staff',
      '/school/staff/extra/extra',
      '/finance/billing/one/payments/two',
      '/school/studentsextended',
      '/unknown',
    ]) {
      expect(resolve(Uri.parse(url)), isNull, reason: url);
    }
  });

  test(
    'direct paths match Svelte any-of gates including narrow exceptions',
    () {
      final byId = {
        for (final group in _grantGroups.entries)
          for (final id in group.key.split(' '))
            id: group.value.isEmpty ? <String>[] : group.value.split(' '),
      };
      expect(byId.length, 135);
      expect(
        routes.where((route) => route.isWorkspace).map((route) => route.id),
        unorderedEquals(byId.keys),
      );
      for (final route in routes) {
        final expected = byId[route.id];
        if (expected == null) {
          expect(route.allows((_) => true), isFalse, reason: route.pattern);
          continue;
        }
        expect(route.grants, unorderedEquals(expected), reason: route.pattern);
        expect(route.allows((grant) => grant != workspace), isFalse);
        expect(
          route.allows((grant) => grant == workspace),
          expected.isEmpty,
          reason: route.pattern,
        );
        for (final permission in expected) {
          expect(
            route.allows({workspace, permission}.contains),
            isTrue,
            reason: '${route.pattern} $permission',
          );
        }
      }
    },
  );

  test(
    'other settings resolves the first granted catalog without dropping queries',
    () {
      final grants = {'WORKSPACE_ACCESS'};
      final uri = Uri.parse(
        '/configuration/other?q=a%20b&k=a&k=b&modal=account-profile#x',
      );
      Uri? target() => WorkspaceNavigation.otherSettings(uri, grants.contains);
      expect(target(), isNull);
      grants.add('STAFF_READ');
      expect(target(), isNull);
      grants.add('DISCIPLINE_VALIDATE');
      expect(target(), uri.replace(path: '/configuration/other/staff-roles'));
      grants.remove('STAFF_READ');
      expect(target(), uri.replace(path: '/configuration/other/discipline'));
      grants.add('ACADEMIC_CATALOG_READ');
      expect(
        target(),
        uri.replace(path: '/configuration/other/academic-disciplines'),
      );
      expect(WorkspaceNavigation.catalogs(grants.contains), [
        'R044',
        'R047',
        'R048',
        'R045',
        'R049',
      ]);
      expect(
        WorkspaceNavigation.otherSettings(target()!, grants.contains),
        isNull,
      );
      grants.remove('WORKSPACE_ACCESS');
      expect(target(), isNull);
    },
  );

  test('pilot exposes only wired links and applies live grants', () {
    final enabled = {workspace, 'STAFF_READ'};
    List<WorkspaceLink> links() =>
        WorkspaceNavigation.visible(enabled.contains);
    expect(links(), [
      WorkspaceLink.dashboard,
      WorkspaceLink.personalInbox,
      WorkspaceLink.staff,
      WorkspaceLink.teachers,
      WorkspaceLink.announcements,
    ]);
    enabled.remove('STAFF_READ');
    enabled.add('STUDENT_READ');
    expect(links(), [
      WorkspaceLink.dashboard,
      WorkspaceLink.personalInbox,
      WorkspaceLink.students,
      WorkspaceLink.announcements,
    ]);
    enabled.add('ACCESS_CONTROL_MANAGE');
    expect(links(), contains(WorkspaceLink.schoolPreferences));
    expect(
      WorkspaceLink.schoolPreferences.module,
      WorkspaceModule.configuration,
    );
    enabled.remove(workspace);
    expect(links(), isEmpty);
    expect(
      WorkspaceNavigation.visible(
        (_) => true,
        classId: 'class',
        dailyAttendance: true,
      ).map((link) => link.uri(classId: 'class').path),
      unorderedEquals([
        ...Destination.values.map((entry) => entry.path),
        '/account/inbox',
        '/school/announcements',
        '/finance/fees',
        '/finance/billing',
        '/configuration/school-preferences',
        '/school/messages',
        '/school/family-feedback',
        '/classes/class/students',
        '/classes/class/teaching',
        '/school/events',
        '/finance/payment',
        '/classes/class/attendance',
        '/classes/class/evaluations',
        '/classes/class/timetable',
        '/school/calendar',
        '/configuration/tools',
        '/classes/class/report-cards',
        '/school/corrections',
        '/configuration/school',
        '/configuration/grade-scales',
        '/configuration/period-grid',
        '/configuration/structure',
        '/configuration/notifications',
        '/configuration/notification-log',
        '/configuration/family-feedback-templates',
        '/configuration/other',
        '/configuration/academic',
        '/configuration/permission-profiles',
      ]),
    );
  });

  test(
    'future modules resolve safely for each active class and attendance mode',
    () {
      final all = WorkspaceLink.values.toSet();
      final links = WorkspaceNavigation.visible(
        (_) => true,
        enabled: all,
        classId: 'A/B',
        dailyAttendance: true,
      );
      expect(links.length, 33);
      for (final link in links) {
        final uri = link.uri(classId: 'A/B');
        expect(resolve(uri)?.link, same(link));
        expect(resolve(uri)?.id, link.id);
        if (link.module == WorkspaceModule.classes) {
          expect(uri.pathSegments[1], 'A/B');
          expect(() => link.uri(), throwsArgumentError);
        }
      }
      expect(
        WorkspaceNavigation.visible(
          (_) => true,
          enabled: all,
        ).any((link) => link.module == WorkspaceModule.classes),
        isFalse,
      );
      expect(
        WorkspaceNavigation.visible(
          (_) => true,
          enabled: all,
          classId: 'current',
        ),
        isNot(contains(WorkspaceLink.attendance)),
      );
      final educator = {
        workspace,
        'STUDENT_READ',
        'PARENT_READ',
        'CLASS_READ',
        'DISCIPLINE_READ',
        'GRADE_READ',
        'ATTENDANCE_READ',
      };
      expect(
        WorkspaceNavigation.visible(
          educator.contains,
          enabled: all,
          classId: 'current',
        ).map((link) => link.module).toSet(),
        {
          WorkspaceModule.dashboard,
          WorkspaceModule.inbox,
          WorkspaceModule.school,
          WorkspaceModule.classes,
        },
      );
    },
  );

  testWidgets('both locales label the entire module and destination catalog', (
    tester,
  ) async {
    for (final language in ['fr', 'en']) {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('fr'), Locale('en')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(Scaffold));
      expect(
        WorkspaceLink.guardians.title(context),
        language == 'fr' ? 'Responsables' : 'Guardians',
      );
      expect(
        WorkspaceModule.inbox.title(context),
        language == 'fr' ? 'Boîte de réception' : 'Inbox',
      );
      for (final module in WorkspaceModule.values) {
        expect(module.title(context), isNotEmpty);
        final names = WorkspaceLink.values
            .where((link) => link.module == module)
            .map((link) => link.title(context))
            .toList();
        expect(names, isNotEmpty);
        expect(names, isNot(contains('')));
        expect(names.toSet().length, names.length);
      }
    }
  });
}
