import 'support/feature_fields.dart';
import 'dart:async';
import 'package:edaya_staff/features/class_groups/class_groups_page.dart';
import 'package:edaya_staff/features/class_groups/class_editor_controller.dart';
import 'package:edaya_staff/features/class_groups/class_groups_controller.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'support/structure_fixture.dart';

StructureFixture setup({List<String> grants = const ['SCHOOL_CONFIGURE']}) {
  final f = StructureFixture(grants: grants)..path = StructureTab.classes.path;
  f.groups.addAll([
    for (final key in ['a', 'b', 'z'])
      {
        'id': key,
        'name': '6th ${key.toUpperCase()}',
        'schoolId': 'one',
        'academicYearId': 'year',
        'gradeLevelId': key == 'z' ? 'other' : 'level',
        'attendanceMode': key == 'a' ? 'daily' : 'session',
      },
  ]);
  for (final active in [true, false]) {
    f.staff.add({
      'id': active ? 'yes' : 'no',
      'schoolId': 'one',
      'isActive': active,
      'accountKind': 'human',
      'firstName': 'Sample',
      'lastName': 'Staff',
    });
  }
  return f;
}

ClassEditorController editor(WidgetTester tester) => tester
    .element(foreground(find.byType(FilledButton)).last)
    .levit
    .find<ClassEditorController>();
ClassGroupsController list(WidgetTester tester) => tester
    .element(find.byTooltip('Table actions'))
    .levit
    .find<ClassGroupsController>();

void main() {
  testWidgets(
    'class profile takes precedence over stale grade, class redirect keeps query',
    (tester) async {
      final f = setup()..path = '${StructureTab.classes.path}/a';
      f.groups.first['homeroomStaffId'] = 'yes';
      f.groups.first['capacity'] = 35;
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?gradeLevel=gone&q=6th&probe=1&probe=2',
        narrow: true,
      );
      expect(f.router.address.path, '${StructureTab.classes.path}/a/profile');
      expect(f.router.address.queryParametersAll['probe'], ['1', '2']);
      expect(f.router.address.queryParameters['gradeLevel'], 'level');
      expect(find.text('Sample Staff'), findsOneWidget);
      expect(find.text('35'), findsOneWidget);
      expect(featureFields, findsNothing);
      await f.close(tester);
    },
  );

  testWidgets(
    'list to profile and back retains search without code redirects',
    (tester) async {
      final f = setup();
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?q=6th&levelQ=Mid',
      );
      await tester.tap(find.text('6th A'));
      await tester.pumpAndSettle();
      expect(f.router.address.path, '${StructureTab.classes.path}/a/profile');
      await tester.tap(find.byTooltip('Back to classes'));
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['q'], '6th');
      expect(f.router.address.queryParameters['levelQ'], 'Mid');
      await f.close(tester);
    },
  );

  testWidgets('stale class cannot fall back to an unrelated class profile', (
    tester,
  ) async {
    final f = setup()..path = '${StructureTab.classes.path}/stale/profile';
    await f.mount(tester, body: const ClassGroupsPage(), query: '?modal=edit');
    expect(find.text('Class not found.'), findsOneWidget);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });

  testWidgets(
    'homeroom teacher failure keeps class details and retries only pending command',
    (tester) async {
      final f = setup(grants: ['SCHOOL_CONFIGURE', 'STAFF_MANAGE'])
        ..path = '${StructureTab.classes.path}/a/profile';
      f.teachers.addAll([
        for (final id in ['first', 'second'])
          {
            'id': id,
            'schoolId': 'one',
            'firstName': id,
            'lastName': 'Teacher',
            'isActive': true,
          },
      ]);
      f.homerooms.add({
        'id': 'item',
        'academicYearId': 'year',
        'classGroupId': 'a',
        'teacherId': 'first',
        'status': 'active',
        'kind': 'homeroom',
      });
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?modal=edit',
      );
      final c = editor(tester);
      expect(c.teacher, 'first');
      c.setTeacher('second');
      c.attendance(false);
      f.failAssignment = true;
      await c.save();
      expect(c.partial, isTrue);
      expect(f.writes.length, 3);
      expect(f.writes[1]['teacherAssignmentId'], 'item');
      f.failAssignment = false;
      await c.save();
      await tester.pumpAndSettle();
      expect(f.writes.length, 4);
      expect(f.writes[2], f.writes[3]);
      expect(find.text('second Teacher'), findsOneWidget);
      await f.close(tester);
    },
  );

  testWidgets(
    'staff manage needed for teacher reassignment and edit requires school configure',
    (tester) async {
      final f = setup(grants: ['SCHOOL_STRUCTURE_READ'])
        ..path = '${StructureTab.classes.path}/a/profile';
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?modal=edit',
      );
      expect(find.text('Editing unavailable.'), findsOneWidget);
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  test('naming fills gaps and only continues unanimous letter suffixes', () {
    expect(suggestClassName(' 6th ', const []), '6th 1');
    expect(suggestClassName('6th', const ['6th 1', '6th 3']), '6th 2');
    expect(suggestClassName('6th', const ['6th A', '6th C']), '6th B');
    expect(suggestClassName('6th', const ['6th A', '6th 2']), '6th 1');
    expect(
      suggestClassName('6th', 'ABCDEFGHIJ'.split('').map((s) => '6th $s')),
      '6th 11',
    );
  });
  testWidgets(
    'scoped class list, count toggle, grade or name search and matching CSV',
    (tester) async {
      final f = setup();
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?gradeLevel=level&q=Sixth&levelQ=Mid',
      );
      final c = list(tester);
      expect(c.matches.length, 2);
      final counts = find.textContaining(RegExp(r'^Students(?: ·|$)'));
      expect(counts, findsWidgets);
      c.toggle('count');
      await tester.pump();
      expect(c.visible('count'), isFalse);
      expect(counts, findsNothing);
      c.submit('6th A');
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['levelQ'], 'Mid');
      expect(f.router.address.queryParameters['q'], '6th A');
      expect(c.csv.last, ['6th A', 'Sixth', null, 'daily']);
      c.type('unknown');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('No matching classes.'), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets(
    'deep-linked class creation, suggestion, capacity, coordinator and retry',
    (tester) async {
      final f = setup();
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?modal=create',
        narrow: true,
      );
      final c = editor(tester);
      expect(c.fields['name']!.text, '6th C');
      expect(c.fields['shortName']!.text, '6th C');
      expect(c.data!.keys, ['yes']);
      c.coordinator('no');
      expect(c.staffId, isNull);
      c.coordinator('yes');
      c.attendance(true);
      void capacity(String value) {
        c.fields['capacity']!.text = value;
        c.change('capacity', value);
      }

      capacity('0');
      expect(c.ready, isFalse);
      capacity('30');
      f.error = 409;
      await c.save();
      expect(c.issue, ClassIssue.invalid);
      f.error = null;
      f.slow = Completer<void>();
      final saved = c.save();
      await c.save();
      f.slow!.complete();
      await saved;
      await tester.pumpAndSettle();
      expect(f.writes.length, 2);
      expect(f.writes.first, f.writes.last);
      expect(f.writes.last['homeroomStaffId'], 'yes');
      expect(f.writes.last['capacity'], 30);
      expect(f.writes.last['academicYearId'], 'year');
      expect(f.writes.last['attendanceMode'], 'daily');
      expect(f.writes.last['gradeLevelId'], 'level');
      expect(f.router.address.queryParameters.containsKey('modal'), isFalse);
      expect(list(tester).groups.length, 3);
      await f.close(tester);
    },
  );
  testWidgets('read-only staff cannot create classes from URL', (tester) async {
    final f = setup(grants: ['SCHOOL_STRUCTURE_READ']);
    await f.mount(
      tester,
      body: const ClassGroupsPage(),
      query: '?modal=create',
    );
    expect(find.text('Creation unavailable.'), findsOneWidget);
    expect(f.writes, isEmpty);
    expect(f.paths.where((s) => s.contains('staff-members')), isEmpty);
    await f.close(tester);
  });
  testWidgets('discard dialog protects class changes at navigation', (
    tester,
  ) async {
    final f = setup();
    await f.mount(
      tester,
      body: const ClassGroupsPage(),
      query: '?gradeLevel=level&modal=create',
    );
    final c = editor(tester);
    c.attendance(true);
    c.close();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(c.daily, isTrue);
    c.close();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
}
