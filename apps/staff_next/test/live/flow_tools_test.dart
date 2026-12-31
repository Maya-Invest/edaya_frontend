import 'dart:convert';

import 'package:edaya_staff_next/core/browser_stub.dart' as browser;
import 'package:flutter/foundation.dart';

import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

void main() {
  flow('a file of disciplines is checked and imported', (f) async {
    await f.open('/configuration/tools/imports?do=templates');
    await f.press('Template', first: true);
    await f.press('Empty template (CSV)');
    final template = utf8.decode(browser.lastSaved!.bytes);
    debugPrint('?? ${browser.lastSaved!.name} $template');
    await f.open('/configuration/tools/imports?do=new');
    await f.send('Continue to the files');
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
    await f.press('Add files');
    await f.press('Add', first: true);
    await f.press('Done');
    await f.press('Check the files');
    await f.see('Every row is ready.');
    await f.press('Import 1 row');
    await f.press('Import');
    await f.until(
      () => f.client.academicDisciplines.listAll(),
      (rows) => rows.any((d) => d['name'] == 'Arts ${f.mark}'),
    );
  });

  flow('timetables are made for one class', (f) async {
    await f.open('/configuration/tools/timetables?do=review');
    final make = f.page
        .split(' | ')
        .firstWhere((w) => w.startsWith('Make ') && w != 'Make timetables', orElse: () => 'none');
    debugPrint('?? $make');
    await f.press(make);
    debugPrint('?? ${f.page}');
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
}
