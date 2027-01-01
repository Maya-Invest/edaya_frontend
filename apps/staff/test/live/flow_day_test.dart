import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'flow.dart';

void main() {
  flow('an incident is reported, edited and closed', (f) async {
    await f.open('/school/events?do=new');
    await f.fill({'students': 'Aka', 'title': 'Vitre ${f.mark}', 'description': 'Un ballon.'});
    await f.send('Report');
    final row = (await f.client.incidents.listAll({'title': 'Vitre ${f.mark}'})).single;
    await f.see('Vitre ${f.mark}');
    await f.press('Edit');
    await f.fill({'description': 'Un ballon, sans blessé.'});
    await f.send('Save');
    await f.press('Close incident');
    await f.fill({'resolution': 'Famille prévenue.'});
    await f.send('Close incident');
    final closed = await f.client.incidents.get(row.id);
    expect((closed['status'], closed['description']), ('resolved', 'Un ballon, sans blessé.'));
  });

  flow('an event is added to the calendar, edited and deleted', (f) async {
    Future<List<Json>> read() => f.client.calendarEvents.listAll({'title': 'Fête ${f.mark}'});
    await f.open('/school/calendar?do=new');
    await f.fill({'title': 'Fête ${f.mark}', 'from': '2027-01-15', 'to': '2027-01-16'});
    await f.send('Add');
    expect(await read(), isNotEmpty);
    await f.open('/school/calendar');
    await f.press('Fête ${f.mark}');
    await f.press('Edit');
    await f.fill({'description': 'Dans la cour'});
    await f.send('Save');
    expect((await read()).first['description'], 'Dans la cour');
    await f.press('Delete');
    await f.send('Delete');
    expect(await read(), isEmpty);
  });

  flow('a lesson is planned, moved and cancelled', (f) async {
    await f.open('/classes/ci-6b/timetable?week=2027-01-18&do=new');
    await f.fill({'subject': '', 'day': '2027-01-20', 'start': '16:00', 'end': '17:00'});
    await f.send('Add');
    final all = await f.client.lessonSessions.listAll({'classGroupId': 'ci-6b'});
    all.sort((a, b) => a.s('createdAt').compareTo(b.s('createdAt')));
    final lesson = all.where((r) => r.s('startsAt').startsWith('2027-01-20T16:00')).last;
    Future<Json> read() => f.client.lessonSessions.get(lesson.id);
    expect((await read())['startsAt'], startsWith('2027-01-20T16:00'));
    Future<void> overlap() async {
      await f.open('/classes/ci-6b/timetable?week=2027-01-18&do=new');
      await f.fill({'subject': '', 'day': '2027-01-20', 'start': '16:30', 'end': '17:30'});
    }

    await overlap();
    await f.see('Your school allows overlaps');
    await f.press('Cancel');
    await f.press('Discard');
    Future<void> enforce(bool strict) async {
      await f.client.runCommand('update-school-configuration', {
        'schoolId': f.work.schoolId,
        'enforceScheduleConflicts': strict,
      });
    }

    await enforce(true);
    try {
      await f.become('a.kone');
      await overlap();
      await f.see('Your school refuses overlaps');
      await tap(f.tester, find.widgetWithText(FilledButton, 'Add').last);
      await f.see('This time overlaps another lesson');
      expect(
        await f.client.lessonSessions.listAll({'classGroupId': 'ci-6b'}),
        unorderedEquals(all),
      );
    } finally {
      await enforce(false);
    }
    await f.become('a.kone');
    await f.open('/classes/ci-6b/timetable/${lesson.id}?week=2027-01-18');
    await f.press('Move');
    await f.fill({'day': '2027-01-21'});
    await f.send('Move');
    expect((await read())['startsAt'], startsWith('2027-01-21T16:00'));
    await f.press('Cancel lesson');
    await f.send('Cancel lesson');
    expect((await read())['status'], 'cancelled');
  }, exclusive: true);
}
