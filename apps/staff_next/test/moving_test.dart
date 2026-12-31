import 'package:flutter/gestures.dart';
import 'package:edaya_staff_next/core/scope.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recorded/tape.dart';
import 'support.dart';

/// Going from page to page, and coming back.
void main() {
  Future<void> open(WidgetTester tester, String address) async {
    await openApp(tester, address, session: Tape('a.kone').session);
    await idle(tester);
  }

  Finder way() => find.byType(BackLink);
  String said(WidgetTester tester) => tester.widget<BackLink>(way()).label;

  testWidgets('a link leaves a way back, with the filters that were there', (tester) async {
    await open(tester, '/school/students?q=aka');
    expect(way(), findsNothing);
    tester.element(find.byType(Workbench)).nav.open('/finance/billing');
    await settle(tester);
    await idle(tester);
    expect(said(tester), 'Students');
    await tap(tester, find.descendant(of: way(), matching: find.text('Students')));
    await idle(tester);
    expect(at(tester), '/school/students?q=aka');
    expect(way(), findsNothing, reason: 'coming back is not another jump');
  });

  testWidgets('the menu starts afresh', (tester) async {
    await open(tester, '/school/students');
    tester.element(find.byType(Workbench)).nav.open('/finance/billing');
    await settle(tester);
    tester.element(find.byType(Workbench)).nav.visit('/classes');
    await settle(tester);
    await idle(tester);
    expect(way(), findsNothing);
  });

  testWidgets('set-up opens on its first section, and its list stays', (tester) async {
    await open(tester, '/configuration');
    expect(at(tester), '/configuration/school');
    await tap(tester, find.text('Weekly grid'));
    await idle(tester);
    expect(at(tester), '/configuration/period-grid');
    expect(find.text('School profile'), findsOneWidget);
    expect(way(), findsNothing);
  });

  testWidgets('an import asks what first, and creates nothing before a file', (tester) async {
    final tape = Tape('a.kone');
    await openApp(tester, '/configuration/tools/imports', session: tape.session);
    await idle(tester);
    await tap(tester, find.text('Students').last);
    expect(at(tester), '/configuration/tools/imports?kind=students');
    final check = find.widgetWithText(FilledButton, 'Check the files');
    expect(tester.widget<FilledButton>(check).onPressed, isNull);
    await tap(tester, find.text('Previous'));
    expect(at(tester), '/configuration/tools/imports');
    expect(tape.sent, isEmpty);
  });

  testWidgets('timetables cannot skip a step that is not answered', (tester) async {
    await open(tester, '/configuration/tools/timetables');
    await tap(tester, find.byType(Checkbox).first);
    expect(find.text('Tick at least one class.'), findsOneWidget);
    await go(tester, '/configuration/tools/timetables?step=review');
    expect(find.text('Which classes need a timetable?'), findsOneWidget);
  });

  testWidgets('the first mouse click on a row opens its record', (tester) async {
    await open(tester, '/school/students');
    final row = find.text('Aka Fanta');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(row));
    await mouse.down(tester.getCenter(row));
    await mouse.up();
    await settle(tester);
    await idle(tester);
    expect(at(tester), startsWith('/school/students/'));
    await mouse.removePointer();
  });
}
