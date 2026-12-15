import 'dart:convert';

import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/class_timetable/class_timetable_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_assignments_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_timetable_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'class_timetable_test.dart' show ScheduleFixture, editor;
import 'teachers_test.dart' show teacher;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'J07 assigned teacher and class agree after a collision is resolved',
    (t) async {
      final f = ScheduleFixture()
        ..extraGrants.addAll(['ACCESS_CONTROL_READ', 'ACCESS_CONTROL_MANAGE']);
      final assignments = <Json>[];
      f.responses['/core/entities/teacher-assignments/list'] = (_) async =>
          assignments;
      f.responses['/core/entities/teachers/list'] = (_) async => [teacher];
      f.responses['/core/commands/assign-teacher'] = (r) async {
        final a = jsonDecode(r.body) as Json;
        assignments.add(a);
        return a;
      };
      const workspace = '/core/queries/get-class-timetable-workspace';
      final initial = f.responses[workspace]!;
      Json? event;
      f.responses[workspace] = (r) async {
        final body = await initial(r) as Json;
        final events = rows(body['timetableEventsRaw']).toList();
        event ??= {
          ...events.first,
          'classSubjectId': 'a',
          'teacherName': 'Maya Aka',
          'lessonSessionId': 'lesson',
        };
        events[0] = event!;
        return {
          ...body,
          'lessonSessionsRaw': [event],
          'teacherAssignmentsRaw': assignments,
          'classSubjectsRaw': [
            {...rows(body['classSubjectsRaw']).single, 'id': 'a'},
          ],
          'timetableEventsRaw': events,
        };
      };
      f.responses['/core/commands/reschedule-occurrence'] = (r) async {
        final body = jsonDecode(r.body) as Json;
        f.writes.add(('move', body));
        event = {
          ...event!,
          'startsAt': body['startsAt'],
          'endsAt': body['endsAt'],
        };
        return event!;
      };
      f.responses['/core/queries/get-teacher-timetable'] = (r) async {
        final id = jsonDecode(r.body)['teacherId'];
        return {
          'teacherId': id,
          'events': [
            if (assignments.any(
              (a) =>
                  a['teacherId'] == id &&
                  a['classSubjectId'] == event!['classSubjectId'],
            ))
              event,
          ],
        };
      };
      await f.open(t, '/school/teachers/w/assignments?modal=form');
      final assignment = t
          .element(find.byType(TextField).first)
          .levit
          .find<AssignmentEditorController>();
      final router = assignment.profile.formRouter;
      assignment.select('g');
      assignment.toggle('a');
      assignment.submit('en');
      await t.pumpAndSettle();
      expect(assignments.single['teacherId'], 'w');
      expect(assignments.single['classSubjectId'], 'a');
      router.open(
        Uri.parse(
          '/classes/g/timetable/lesson/details?week=2026-12-14&modal=reschedule',
        ),
      );
      await t.pumpAndSettle();
      final move = editor(t);
      expect(move.unavailable, true);
      expect(move.conflict, true);
      move.pick(DateTime.utc(2026, 12, 16));
      expect(move.unavailable, false);
      expect(move.conflict, false);
      expect(move.ready, true);
      await move.save();
      await t.pumpAndSettle();
      expect(f.writes.single.$2['lessonSessionId'], 'lesson');
      final table = t
          .element(find.text('Geometry'))
          .levit
          .find<ClassTimetableController>();
      final lesson = table.data!.byId('lesson')!;
      expect(lesson.start, DateTime.utc(2026, 12, 16, 10));
      router.open(Uri.parse('/school/teachers/w/timetable?date=2026-12-16'));
      await t.pumpAndSettle();
      final schedule = t
          .element(find.text('Geometry'))
          .levit
          .find<TeacherTimetableController>();
      final copy = schedule.data!['2026-12-16']!.single;
      expect(copy['lessonSessionId'], lesson.id);
      expect(copy['classGroupId'], 'g');
      expect(DateTime.parse(copy['startsAt']), lesson.start);
      expect(DateTime.parse(copy['endsAt']), lesson.end);
      schedule.open(copy);
      await t.pumpAndSettle();
      expect(router.address.path, '/classes/g/timetable/lesson/details');
      await f.close(t);
    },
  );
}
