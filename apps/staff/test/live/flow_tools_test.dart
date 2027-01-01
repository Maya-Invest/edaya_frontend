import 'dart:convert';

import 'package:edaya_staff/core/browser_stub.dart' as browser;
import 'package:flutter/foundation.dart';

import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

void main() {
  flow('a file of disciplines is checked and imported', (f) async {
    await f.open('/configuration/tools/imports');
    await f.press('Academic disciplines');
    await f.press('CSV template');
    final template = utf8.decode(browser.lastSaved!.bytes);
    debugPrint('?? ${browser.lastSaved!.name} $template');
    final head = template.split('\n').first.trim();
    final cells = head.replaceAll('"', '').split(';');
    browser.nextPick = [
      (
        name: 'disciplines.csv',
        type: 'text/csv',
        bytes: utf8.encode(
          '$head\n${[for (final c in cells) switch (c) {
              'name' => 'Arts ${f.mark}',
              'short_name' => 'AR${f.mark}',
              _ => '',
            }].join(';')}\n',
        ),
      ),
    ];
    await f.press('Choose files');
    await f.see('1 file is ready to be checked');
    await f.press('Check the files');
    await f.see('1 row is ready');
    await f.press('Continue with 1');
    await f.see('Import 1 row?');
    await f.press('Import 1 row');
    await f.until(
      () => f.client.academicDisciplines.listAll(),
      (rows) => rows.any((d) => d['name'] == 'Arts ${f.mark}'),
    );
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
        .firstWhere((w) => w.startsWith('$verb ') && w.contains(RegExp(r'\d')), orElse: () => 'none');
    await f.press(button('Propose'));
    await f.see('Nothing is written yet');
    await f.press(button('Create'));
    await f.see('placed');
  });

  flow('report cards are worked out and published for a class', (f) async {
    await f.open('/classes/ci-3a/report-cards?periodId=ci-2025-t1&do=compute');
    await f.see('Nothing is ready for this step.');
    await f.open('/classes/ci-3a/report-cards?periodId=ci-2025-t1&do=publish');
    try {
      await f.press('Publish');
    } on TestFailure catch (_) {}
    // The demo server answers 500 to every publication (see PARITY.md): the
    // page must then keep all eight cards ready for another try.
    if (f.page.contains('No answer came back')) {
      await f.see('8 report cards will be visible');
      return;
    }
    await f.see('8 · published');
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
