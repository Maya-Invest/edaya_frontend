import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

void main() {
  flow('leaving school settings asks before abandoning a name', (f) async {
    const edit = '/configuration/school?do=identity';
    final before = (await f.client.schools.get(f.work.schoolId))['name'];
    final change = 'Pending ${f.mark}';
    await f.open(edit);
    await f.fill({'name': change});
    await f.open('/dashboard');
    await f.press('Keep editing');
    expect(find.text(change), findsOneWidget);
    await f.open('/dashboard');
    await f.press('Discard');
    expect(f.address, '/dashboard');
    await f.open(edit);
    expect(find.text(change), findsNothing);
    expect((await f.client.schools.get(f.work.schoolId))['name'], before);
  }, exclusive: true);

  flow(
    'only the scheduler who began the lesson can recover its time',
    (f) async {
      const edit = '/classes/ci-6b/timetable?week=2027-01-18&do=new';
      Future<Set<String>> lessons() async => {
        for (final lesson in await f.client.lessonSessions.listAll({'classGroupId': 'ci-6b'}))
          lesson.id,
      };
      String start() => f.tester.widget<TimeField>(find.byKey(const ValueKey('field-start'))).value;
      final before = await lessons();
      await f.open(edit);
      await f.fill({'subject': '', 'day': '2027-01-20', 'start': '15:23', 'end': '16:23'});
      await f.become('a.kone');
      await f.open(edit);
      expect(start(), '08:00');
      expect(find.text('Start over'), findsNothing);
      await f.become('f.assi');
      await f.open(edit);
      expect(start(), '15:23');
      await f.press('Start over');
      expect(start(), '08:00');
      await f.become('f.assi');
      await f.open(edit);
      expect(start(), '08:00');
      expect(await lessons(), before);
    },
    as: 'f.assi',
    exclusive: true,
  );
}
