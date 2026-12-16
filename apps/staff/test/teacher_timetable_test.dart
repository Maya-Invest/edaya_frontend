import 'dart:convert';
import 'package:edaya_staff/features/teachers/teacher_timetable_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'teachers_test.dart' show TeacherFixture;

const path = '/school/teachers/w/timetable';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('zoned year covers local first and last instants', () {
    final year = agendaRange(
      DateTime.utc(2026, 1, 1),
      DateTime.utc(2026, 12, 31),
      'America/Toronto',
    );
    expect(year, (start: '2026-01-01', end: '2027-01-01'));
    expect(
      agendaRange(
        DateTime.utc(2026, 1, 1),
        DateTime.utc(2026, 12, 31),
        'Asia/Tokyo',
      ).start,
      '2025-12-31',
    );
  });
  testWidgets(
    'annual teacher agenda resolves old week filter, school range and lesson link',
    (t) async {
      final f = TeacherFixture(timetable: true);
      f.responses['/core/queries/get-teacher-timetable'] = (r) async {
        expectSync(jsonDecode(r.body), {
          'teacherId': 'w',
          'startDate': '2026-09-01',
          'endDate': '2027-06-01',
        });
        return {
          'teacherId': 'w',
          'events': [
            for (final date in [
              '2026-08-01',
              '2026-12-15',
              '2026-12-17',
              '2027-06-09',
            ])
              {
                'id': 'event',
                'kind': 'lesson',
                'classGroupId': 'g',
                'lessonSessionId': 'lesson',
                'title': 'Geometry $date',
                'startsAt': '${date}T08:00:00Z',
                'endsAt': '${date}T09:00:00Z',
              },
          ],
        };
      };
      await f.open(t, '$path?week=2026-12-15', width: 360);
      final c = t
          .element(find.text('Geometry 2026-12-15'))
          .levit
          .find<TeacherTimetableController>();
      expect(c.uri.queryParameters['date'], '2026-12-15');
      expect(c.uri.queryParameters.containsKey('week'), false);
      expect(c.data!.length, 2);
      c.go(DateTime.utc(2026, 12, 16));
      await t.pumpAndSettle();
      expect(c.earlier, '2026-12-15');
      expect(c.days, ['2026-12-16', '2026-12-17']);
      final actions = find.byTooltip('Actions du tableau');
      await t.ensureVisible(actions);
      await t.tap(actions);
      await t.pumpAndSettle();
      await t.tap(find.text('Jour précédent avec séances'));
      await t.pumpAndSettle();
      expect(c.date, '2026-12-15');
      final router = c.profile.formRouter;
      c.open(c.data!.values.first.single);
      await t.pumpAndSettle();
      expect(router.address.path, '/classes/g/timetable/lesson/details');
      await f.close(t);
    },
  );
  testWidgets(
    'teacher timetable denies foreign response and lacks queries without permission',
    (t) async {
      for (final allow in [true, false]) {
        final f = TeacherFixture(timetable: allow);
        f.responses['/core/queries/get-teacher-timetable'] = (_) async => {
          'teacherId': 'other',
          'events': [],
        };
        await f.open(t, path);
        expect(f.paths.any((p) => p.endsWith('/get-teacher-timetable')), allow);
        expect(find.textContaining('Aucune séance'), findsNothing);
        await f.close(t);
      }
    },
  );
}
