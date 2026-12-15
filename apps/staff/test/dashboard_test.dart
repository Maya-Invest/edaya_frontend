import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/dashboard/dashboard_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'incidents_test.dart' show IncidentFixture;

const targets = {
  'overdue_fees': '/finance/billing',
  'unpublished_report_cards': '/configuration/structure/details',
  'pending_justifications': '/school/students',
  'high_severity_incidents': '/school/events',
  'pending_student_photos': '/school/students?photoReview=pending',
  'incomplete_grading': '/classes/a/evaluations',
};

class DashboardFixture extends IncidentFixture {
  bool denied = false, empty = false;
  final groups = <Json>[
    for (final id in ['a', 'b'])
      {
        'id': id,
        'name': id,
        'gradeLevelId': 'grade',
        'academicYearId': 'y',
        'schoolId': 'one',
        'attendanceMode': id == 'b' ? 'daily' : 'session',
      },
  ];
  DashboardFixture() {
    extraGrants.addAll([
      'TIMETABLE_READ',
      'PAYMENT_READ',
      'SCHOOL_CONFIGURE',
      'ASSESSMENT_READ',
      'ATTENDANCE_READ',
    ]);
    responses['/core/queries/get-staff-shell-supplement'] = (_) async => {
      'classes': groups,
      'counts': {'schoolId': 'one'},
    };
    responses['/core/queries/get-school-overview'] = (_) async => {
      'schoolId': denied ? 'foreign' : 'one',
      'academicYearId': 'y',
      'academicPeriodId': null,
      'generatedAt': '2026-12-01T14:00:00Z',
      'kpis': {
        'studentCount': 0,
        'openIncidentCount': 1,
        'attendanceRateToday': null,
        'overdueFeeCount': 0,
      },
      'actionItems': [
        if (!empty)
          for (final key in targets.keys) {'key': key, 'count': 1},
      ],
      'areaHealth': {
        'students': {},
        'academics': {},
        'finance': {},
        'schoolLife': {},
      },
      'upcoming': [
        if (!empty)
          {
            'id': 'a',
            'date': '2026-12-22',
            'title': 'Assembly',
            'kind': 'calendar',
            'highlight': true,
          },
      ],
      'classRiskRows': [
        if (!empty)
          {
            'classGroupId': 'b',
            'className': 'Class B',
            'riskLevel': 'needs_action',
          },
      ],
    };
  }
}

DashboardController view(WidgetTester t) =>
    t.element(find.text('Présence du jour')).levit.find<DashboardController>();
void main() {
  for (final published in [false, true]) {
    testWidgets(
      'preserve API order and select among published periods when available: $published',
      (t) async {
        final f = DashboardFixture();
        Json period(
          String id,
          String start, {
          String school = 'one',
          String year = 'y',
          bool active = true,
        }) => {
          'schoolId': school,
          'academicYearId': year,
          'id': id,
          'name': id,
          'startDate': start,
          'endDate': '2027-06-01',
          'isPublished': published && active,
        };
        f.responses['/core/queries/get-academic-context'] = (_) async => {
          'school': {'id': 'one'},
          'years': [
            {
              'id': 'y',
              'schoolId': 'one',
              'name': '2026',
              'startDate': '2026-09-01',
              'endDate': '2027-06-01',
              'status': 'published',
            },
          ],
          'periods': [
            period('B', '2027-01-01'),
            period('A', '2026-09-01'),
            period('draft', '2026-11-01', active: false),
            period('invalid', '2026-09-01', school: 'other'),
            period('old', '2026-09-01', year: 'z'),
          ],
        };
        await f.open(
          t,
          published ? '/dashboard?periodId=draft' : '/dashboard',
          phone: true,
        );
        final c = view(t);
        expect(c.periods.map((p) => p.id), ['B', 'A', if (!published) 'draft']);
        expect(c.period, published ? 'A' : 'draft');
        await c.select('B');
        await t.pumpAndSettle();
        expect(c.period, 'B');
        await c.select('invalid');
        expect(c.period, 'B');
        await f.close(t);
      },
    );
  }

  testWidgets(
    'daily attendance, classroom, calendar and six action destinations return to dashboard',
    (t) async {
      final f = DashboardFixture();
      await f.open(t, '/dashboard', phone: true);
      final c = view(t);
      final summary = c.summarize(c.data!, const StaffLabels('en'));
      expect(summary.metrics.first.value, '0');
      expect(summary.metrics[1].value, '—');
      expect(summary.actions.length, 6);
      expect(summary.classes.single.classId, 'b');
      final router = c.shell.router;
      for (final entry in {
        ...targets,
        'attendance': '/classes/b/attendance',
        'risk': '/classes/b/students',
        'calendar': '/school/calendar',
      }.entries) {
        final current = view(t);
        final dest = switch (entry.key) {
          'attendance' => current.target(WorkspaceLink.attendance),
          'risk' => current.target(WorkspaceLink.classStudents, id: 'b'),
          'calendar' => current.target(WorkspaceLink.calendar),
          _ => current.action(entry.key),
        };
        expect(dest.toString(), entry.value);
        if (entry.key == 'risk') {
          current.openClass('b');
        } else {
          current.open(dest!);
        }
        await t.pump();
        expect(router.address.toString(), entry.value);
        router.open(Uri.parse('/dashboard'));
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets(
    'without matching permissions actions, class links and calendar disappear',
    (t) async {
      final f = DashboardFixture()
        ..extraGrants.clear()
        ..restricted = true;
      await f.open(t, '/dashboard');
      final c = view(t);
      final summary = c.summarize(c.data!, const StaffLabels('en'));
      expect(summary.actions, isEmpty);
      expect(summary.classes.single.classId, isNull);
      expect(summary.metrics.every((m) => m.uri == null), true);
      expect(summary.groups.every((g) => g.$3 == null), true);
      await f.close(t);
    },
  );
  testWidgets('empty dashboard and mismatched school fail closed', (t) async {
    final f = DashboardFixture()..empty = true;
    await f.open(t, '/dashboard');
    final c = view(t);
    expect(find.text('Aucun élément.'), findsWidgets);
    f.denied = true;
    await c.refresh();
    await t.pumpAndSettle();
    expect(c.denied, true);
    expect(c.data, isNull);
    await f.close(t);
  });
}
