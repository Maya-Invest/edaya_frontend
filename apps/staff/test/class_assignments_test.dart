import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/class_groups/class_assignments_controller.dart';
import 'package:edaya_staff/features/class_groups/class_groups_page.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/structure_fixture.dart';

final base = StructureTab.classes.path;
const read = ['SCHOOL_CONFIGURE', 'STAFF_READ', 'ACCESS_CONTROL_READ'];
const manage = [...read, 'STAFF_MANAGE', 'ACCESS_CONTROL_MANAGE'];

class _Setup extends StructureFixture {
  _Setup({super.grants = manage}) {
    path = '$base/group/assignments';
    groups.add({
      'id': 'group',
      'schoolId': 'one',
      'academicYearId': 'year',
      'name': 'Alpha',
      'gradeLevelId': 'level',
      'attendanceMode': 'daily',
    });
    for (final id in ['active', 'inactive']) {
      staff.add({
        'id': id,
        'isActive': id == 'active',
        'accountKind': 'human',
        'firstName': 'Awa',
        'lastName': id,
        'schoolId': 'one',
      });
    }
  }
  final assignments = <Json>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    if (path.endsWith('/permission-catalog')) {
      paths.add(path);
      return <String, dynamic>{
            'items': [
              for (final permission in [
                'CLASS_READ',
                'SCHOOL_CONFIGURE',
                'ATTENDANCE_RECORD',
              ])
                {
                  'permission': permission,
                  'staffAssignable': permission != 'SCHOOL_CONFIGURE',
                  'assignmentTargets': [
                    permission == 'ATTENDANCE_RECORD'
                        ? 'lesson_session'
                        : 'class_group',
                  ],
                },
            ],
          }
          as T;
    }
    if (path.endsWith('/staff-assignments/list')) {
      expectSync(options!.body, containsPair('academicYearId', 'year'));
      expectSync(options.body, containsPair('classGroupId', 'group'));
      return assignments as T;
    }
    final result = await super.request<T>(method, path, options: options);
    if (path.endsWith('/assign-staff')) {
      assignments.removeWhere((r) => r['id'] == writes.last['id']);
      assignments.add(writes.last);
    }
    if (path.endsWith('/remove-staff-assignment')) {
      assignments.removeWhere(
        (r) => r['id'] == writes.last['staffAssignmentId'],
      );
    }
    return result;
  }
}

ClassAssignmentsController editor(WidgetTester t) => t
    .element(find.byType(TextField).last)
    .levit
    .find<ClassAssignmentsController>();
void main() {
  testWidgets(
    'active staff, eligible permissions, stable retry id, edit and remove',
    (tester) async {
      final f = _Setup();
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?modal=form',
      );
      final c = editor(tester);
      expect(c.members, {'active': 'Awa active'});
      expect(c.data!.permissions, ['CLASS_READ']);
      c.choose('inactive');
      c.toggle('SCHOOL_CONFIGURE');
      await c.save();
      expect(f.writes, isEmpty);
      expect(c.invalid, true);
      c.choose('active');
      c.toggle('CLASS_READ');
      c.responsibility.text = ' Mentor ';
      f.error = 409;
      await c.save();
      await tester.pumpAndSettle();
      expect(c.failed, true);
      expect(f.writes.single['responsibility'], 'Mentor');
      expect(f.writes.single['permissions'], ['CLASS_READ']);
      f.error = null;
      c.save();
      c.save();
      await tester.pumpAndSettle();
      expect(f.writes.length, 2);
      expect(f.writes.first, f.writes.last);
      expect(find.text('Awa active · Mentor'), findsOneWidget);
      await tester.tap(find.text('Edit staff assignment'));
      await tester.pumpAndSettle();
      final edit = editor(tester);
      expect(edit.selected, {'CLASS_READ'});
      expect(edit.dirty, false);
      edit.responsibility.text = 'Coach';
      edit.save();
      await tester.pumpAndSettle();
      expect(f.writes.last['id'], f.writes.first['id']);
      await tester.tap(find.byTooltip('Remove staff assignment'));
      await tester.pumpAndSettle();
      expect(find.text('Awa active · Coach'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(f.writes.last, {'staffAssignmentId': f.writes.first['id']});
      expect(f.assignments, isEmpty);
      await f.close(tester);
    },
  );
  for (final grants in [
    read,
    [...read, 'STAFF_MANAGE'],
    manage,
  ]) {
    testWidgets('refuse stale or unauthorized class assignment $grants', (
      tester,
    ) async {
      final f = _Setup(grants: grants);
      f.assignments.add({
        'id': 'wrong',
        'staffId': 'active',
        'academicYearId': 'another',
        'classGroupId': 'group',
        'responsibility': 'Ignore',
      });
      await f.mount(
        tester,
        body: const ClassGroupsPage(),
        query: '?modal=form&modalTarget=wrong',
        narrow: true,
      );
      expect(find.text('Action unavailable.'), findsOneWidget);
      expect(
        find.text('Assign staff'),
        identical(grants, manage) ? findsOneWidget : findsNothing,
      );
      expect(f.paths.any((p) => p.contains('permission-catalog')), false);
      expect(f.writes, isEmpty);
      await f.close(tester);
    });
  }
  for (final tail in ['', '/group', '/group/profile', '/group/assignments']) {
    testWidgets(
      'legacy class path $tail preserves search, repeated values and tab',
      (tester) async {
        final f = _Setup()..path = '/configuration/classes$tail';
        await f.mount(
          tester,
          body: const ClassGroupsPage(),
          query: '?q=Alpha&tag=a&tag=b',
        );
        expect(
          f.router.address.path,
          tail == '/group' ? '$base/group/profile' : '$base$tail',
        );
        expect(f.router.address.queryParametersAll['tag'], ['a', 'b']);
        expect(f.router.address.queryParameters['q'], 'Alpha');
        expect(f.writes, isEmpty);
        await f.close(tester);
      },
    );
  }
}
