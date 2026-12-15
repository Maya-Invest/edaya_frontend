import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/class_timetable/class_timetable_controller.dart';
import 'package:edaya_staff/features/class_timetable/schedule_editor_controller.dart';
import 'package:edaya_staff/features/class_timetable/timetable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'class_teaching_test.dart' show TeachingFixture;

const path = '/classes/g/timetable', week = 'week=2026-12-14';

class ScheduleFixture extends TeachingFixture {
  ScheduleFixture({bool manage = true}) {
    responses['/core/entities/teacher-unavailabilities/list'] = (_) async => [
      {
        'teacherId': 'w',
        'academicYearId': 'y',
        'recurrence': 'weekly',
        'dayOfWeek': 'tuesday',
        'startTime': '10:00',
        'endTime': '11:00',
        'isActive': true,
      },
    ];
    extraGrants.addAll([
      'TIMETABLE_READ',
      if (manage) 'TIMETABLE_MANAGE',
      'ASSESSMENT_MANAGE',
    ]);
    responses['/core/queries/get-class-timetable-workspace'] = (r) async {
      queries.add(jsonDecode(r.body));
      const lesson = {
        'id': 'lesson',
        'classSubjectId': 'm',
        'classGroupId': 'g',
        'schoolId': 'one',
        'status': 'pending',
        'startsAt': '2026-12-15T10:00:00Z',
        'endsAt': '2026-12-15T11:00:00Z',
      };
      return {
        'subjectsRaw': [
          {
            'id': 'math',
            'name': 'Mathématiques',
            'schoolId': 'one',
            'academicYearId': 'y',
          },
        ],
        'classSubjectsRaw': [
          {
            'id': 'm',
            'classGroupId': 'g',
            'subjectId': 'math',
            'isOffered': true,
          },
        ],
        'lessonSessionsRaw': [lesson],
        'teacherAssignmentsRaw': [
          {'teacherId': 'w', 'classSubjectId': 'm', 'status': 'active'},
        ],
        'timetableEventsRaw': [
          {
            ...lesson,
            'kind': 'lesson',
            'title': 'Geometry',
            'teacherName': 'Ada',
          },
          {
            ...lesson,
            'kind': 'lesson',
            'title': 'Wrong',
            'id': 'foreign',
            'classGroupId': 'other',
          },
          {...lesson, 'kind': 'assessment', 'title': 'Quiz', 'id': 'quiz'},
          {
            ...lesson,
            'kind': 'lesson',
            'title': 'Canceled',
            'id': 'cancelled',
            'status': 'cancelled',
          },
        ],
        'homeworkAssessmentsRaw': [
          {
            'id': 'task',
            'classGroupId': 'g',
            'classSubjectId': 'm',
            'title': 'Task',
            'dueAt': '2026-12-20T12:00:00Z',
          },
        ],
        'resourcesRaw': [
          {'kind': 'location', 'name': 'B2', 'id': 'B'},
        ],
        'resourceAssignmentsRaw': [
          {'resourceId': 'B', 'lessonSessionId': 'lesson'},
        ],
        'calendarEventsRaw': [
          {
            'scopeKind': 'school',
            'academicYearId': 'y',
            'isNonSchoolDay': true,
            'startDate': '2026-12-18',
            'endDate': '2026-12-19',
            'title': 'Holiday',
          },
        ],
      };
    };
    for (final action in [
      'save-schedule',
      'reschedule-occurrence',
      'update-lesson-session',
      'cancel-lesson-session',
      'create-assessment',
    ]) {
      responses['/core/commands/$action'] = (r) async {
        writes.add((action, jsonDecode(r.body)));
        return {};
      };
    }
  }
  final queries = <Json>[];
  final writes = <(String, Json)>[];
}

ScheduleEditorController editor(WidgetTester t) => t
    .element(find.byType(FilledButton).last)
    .levit
    .find<ScheduleEditorController>();
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'compact weekly view includes weekend deadlines, hides foreign events and preserves query',
    (tester) async {
      final f = ScheduleFixture();
      await f.open(tester, '$path?$week', width: 360);
      expect(find.text('Task'), findsOneWidget);
      expect(find.text('Wrong'), findsNothing);
      final c = tester
          .element(find.text('Geometry'))
          .levit
          .find<ClassTimetableController>();
      expect(c.data!.byId('lesson')!.room, 'B2');
      expect(
        c.data!.unavailable(
          'm',
          DateTime.utc(2026, 12, 15, 10),
          DateTime.utc(2026, 12, 15, 11),
        ),
        true,
      );
      expect(
        c.data!.unavailable(
          'm',
          DateTime.utc(2026, 12, 15, 11),
          DateTime.utc(2026, 12, 15, 12),
        ),
        false,
      );
      await c.export('en');
      expect(f.commands.single.$2['templateKey'], 'class-timetable.v1');
      expect(c.data!.closed('2026-12-19'), true);
      expect(c.data!.closed('2026-12-20'), false);
      expect(
        c.data!.conflict(
          DateTime.utc(2026, 12, 15, 10),
          DateTime.utc(2026, 12, 15, 11),
          'lesson',
        ),
        true,
      );
      c.submit('ada');
      await tester.pumpAndSettle();
      expect(find.text('Quiz'), findsNothing);
      c.offset(1);
      await tester.pumpAndSettle();
      expect(c.params['week'], '2026-12-21');
      expect(c.params['q'], 'ada');
      expect(f.queries.single['classGroupId'], 'g');
      await f.close(tester);
    },
  );
  testWidgets(
    'bare lesson addresses preserve class filters, canceled events and quizzes cannot be edited',
    (tester) async {
      final f = ScheduleFixture();
      await f.open(tester, '$path/lesson?$week&q=a&q=b');
      final c = tester
          .element(find.text('Geometry'))
          .levit
          .find<ClassTimetableController>();
      expect(c.uri.path, '$path/lesson/details');
      expect(c.uri.queryParametersAll['q'], ['a', 'b']);
      expect(c.canChange(c.selected!), true);
      expect(c.canChange(c.data!.byId('cancelled')!), false);
      expect(c.canChange(c.data!.byId('quiz')!), false);
      expect(c.canLog(c.data!.byId('quiz')!), false);
      await f.close(tester);
    },
  );
  for (final action in [
    'new-session',
    'create-schedule',
    'reschedule',
    'edit-event',
    'cancel',
  ]) {
    testWidgets(
      '$action validates, writes once and returns to the correct week',
      (tester) async {
        final f = ScheduleFixture();
        final detail = ['edit-event', 'cancel', 'reschedule'].contains(action);
        await f.open(
          tester,
          '$path${detail ? '/lesson/details' : ''}?$week&modal=$action',
        );
        final c = editor(tester);
        if (action == 'reschedule') {
          expect(c.ready, false);
          c.pick(DateTime.utc(2026, 12, 18));
          expect(c.blocked, true);
          c.pick(DateTime.utc(2026, 12, 16));
        } else if (action != 'cancel') {
          c.change('title', 'Lesson');
          c.change('subject', 'm');
          if (!detail) c.pick(DateTime.utc(2026, 12, 16));
        }
        expect(c.ready, true);
        await Future.wait([c.save(), c.save()]);
        await tester.pumpAndSettle();
        final (op, body) = f.writes.single;
        if (!detail) {
          expect(op, 'save-schedule');
          expect(body['materialize'], true);
          expect(
            body['schedule']['dayOfWeek'],
            action == 'create-schedule' ? 'wednesday' : null,
          );
          expect(
            body['schedule']['specificDate'],
            action == 'create-schedule' ? null : '2026-12-16T00:00:00.000Z',
          );
        } else {
          expect(body['lessonSessionId'], 'lesson');
          if (action == 'reschedule') {
            expect(body['startsAt'], '2026-12-16T10:00:00.000Z');
          }
          if (action == 'edit-event') expect(body['displayLabel'], 'Lesson');
        }
        expect(find.text('Geometry'), findsOneWidget);
        await f.close(tester);
      },
    );
  }
  testWidgets('read-only links cannot open an action', (tester) async {
    final f = ScheduleFixture(manage: false);
    await f.open(tester, '$path/lesson/details?modal=cancel');
    expect(find.text('Geometry'), findsOneWidget);
    expect(find.text('Annuler la séance'), findsNothing);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  test(
    'monday anchor uses calendar arithmetic',
    () => expect(
      firstOfWeek(DateTime.utc(2027, 1, 3)),
      DateTime.utc(2026, 12, 28),
    ),
  );
}
