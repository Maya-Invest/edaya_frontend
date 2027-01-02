import 'dart:convert';

import 'package:edaya_staff/core/browser_stub.dart' as browser;
import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';
import 'server.dart';

void main() {
  flow('one import updates two matched disciplines and adds another', (f) async {
    await f.open('/configuration/tools/imports');
    await f.see('Academic disciplines');
    const existing = ['Arts', 'Music'];
    for (final subject in existing) {
      await f.client.configureAcademicDiscipline({
        'id': '$subject-${f.mark}',
        'name': '$subject ${f.mark}',
        'shortName': 'X${subject[0]}${f.mark}',
      });
    }
    await f.press('Academic disciplines');
    await f.press('CSV template');
    final template = utf8.decode(browser.lastSaved!.bytes);
    final head = template.split('\n').first.trim();
    final cells = head.replaceAll('"', '').split(';');
    String line(String subject) => [
      for (final c in cells)
        switch (c) {
          'name' => '$subject ${f.mark}',
          'short_name' => '${subject[0]}${f.mark}',
          _ => '',
        },
    ].join(';');
    final csv = [
      head,
      for (final name in [...existing, 'Dance']) line(name),
      '',
    ].join('\n');
    browser.nextPick = [(name: 'disciplines.csv', type: 'text/csv', bytes: utf8.encode(csv))];
    await f.press('Choose files');
    await f.see('1 file is ready to be checked');
    await f.press('Check the files');
    await f.see('2 rows look like records');
    await f.press('Update the records found');
    await f.see('3 rows are ready');
    await f.press('Continue with 3');
    await f.see('Import 3 rows?');
    await f.press('Import 3 rows');
    final rows = await f.until(
      () => f.client.academicDisciplines.listAll(),
      (rows) => rows.any((d) => d['name'] == 'Dance ${f.mark}'),
    );
    for (final subject in existing) {
      final row = rows.singleWhere((d) => d['name'] == '$subject ${f.mark}');
      expect(row.id, '$subject-${f.mark}');
      expect(row['shortName'], '${subject[0]}${f.mark}');
    }
  });

  flow('timetables are made, one step at a time', (f) async {
    await f.open('/configuration/tools/timetables');
    await f.press('Continue');
    await f.see('For which dates?');
    await f.press('Continue');
    await f.see('How should the lessons be placed?');
    await f.press('Continue');
    await f.see('Is this right?');
    String button(String verb) => f.page
        .split(' | ')
        .firstWhere(
          (w) => w.startsWith('$verb ') && w.contains(RegExp(r'\d')),
          orElse: () => 'none',
        );
    Future<Set<String>> lessons() async => {
      for (final row in await f.client.lessonSessions.listAll({'classGroupId': 'ci-6a'})) row.id,
    };
    final before = await lessons();
    await f.press(button('Propose'));
    await f.see('Nothing is written yet');
    expect(await lessons(), before);
    await f.press(button('Create'));
    await f.see('placed');
    expect((await lessons()).difference(before), isNotEmpty);
  }, exclusive: true);

  flow('the family sees the classroom unless the lesson has its own room', (f) async {
    // This historical lesson has a roll, so it stays visible to the family.
    const lessonId = 'sch-ci-sess-abs-a1:2026-09-16';
    await f.open('/classes/ci-6a/timetable?week=2026-09-14');
    final guardian = await f.client.guardians.get('ci-g1');
    final family = (await f.tester.runAsync(
      () => familyClient(guardian.s('email'), school: f.work.schoolId, guardian: guardian.id),
    ))!;
    Future<String?> room() async {
      final day = await family.getStudentTimetable({
        'studentId': 'ci-s1',
        'startDate': '2026-09-16',
        'endDate': '2026-09-16',
      });
      return day.list('events').singleWhere((e) => e['lessonSessionId'] == lessonId).opt('room');
    }

    for (final name in ['Classroom', 'Lab']) {
      await f.client.resources.save({
        'schoolId': f.work.schoolId,
        'id': '$name-${f.mark}',
        'name': '$name ${f.mark}',
        'kind': 'location',
      });
    }
    await f.client.resourceAssignments.save({
      'id': 'class-${f.mark}',
      'resourceId': 'Classroom-${f.mark}',
      'classGroupId': 'ci-6a',
    });
    expect(await room(), 'Classroom ${f.mark}');
    await f.client.resourceAssignments.save({
      'id': 'lesson-${f.mark}',
      'resourceId': 'Lab-${f.mark}',
      'lessonSessionId': lessonId,
    });
    expect(await room(), 'Lab ${f.mark}');
  });

  flow('report cards are worked out and published for a class', (f) async {
    await f.open('/classes/ci-3a/report-cards?periodId=ci-2025-t1&do=compute');
    await f.see('Nothing is ready for this step.');
    await f.open('/classes/ci-3a/report-cards?periodId=ci-2025-t1&do=publish');
    Future<List<Json>> cards(String status) => f.client.results.listAll({
      'classGroupId': 'ci-3a',
      'periodId': 'ci-2025-t1',
      'status': status,
    });
    final drafts = await cards('draft');
    expect(drafts, hasLength(8));
    final first = drafts.first;
    await expectLater(
      f.client.publishReportCardResult({
        'id': first.id,
        'studentId': first['studentId'],
        'periodId': first['periodId'],
        'reviewedDraftVersion': first.i('version') + 1,
        'reviewedGradingRevision': first['gradingPolicyRevision'],
        'reviewedReportConfigurationRevision': first['reportConfigurationRevision'],
      }),
      throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)),
    );
    expect(await cards('draft'), unorderedEquals(drafts));
    expect(await cards('published'), isEmpty);

    await f.see('8 report cards will be visible');
    await f.press('Publish');
    await f.see('8 report cards published.');
    final published = await cards('published');
    expect(published.map((r) => r.id), unorderedEquals(drafts.map((r) => r.id)));
    expect(published.map((r) => r['status']), everyElement('published'));
    expect(await cards('draft'), isEmpty);
  });

  flow('a teacher is named for a subject from its class', (f) async {
    final gaps = await f.client.teacherAssignments.listAll({'academicYearId': f.work.yearId});
    final held = {
      for (final row in gaps)
        if (row['status'] == 'active') row['classSubjectId'],
    };
    final offer = (await f.client.classSubjects.listAll({
      'classGroupId': 'ci-6b',
    })).firstWhere((row) => held.contains(row.id));
    await f.open('/classes/ci-6b/teaching/${offer.id}');
    await f.press('Add another teacher');
    await f.see('Teacher');
    await f.open('/classes');
    await f.see('to fill');
  });
}
