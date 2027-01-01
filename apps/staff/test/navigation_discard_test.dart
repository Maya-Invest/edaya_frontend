import 'dart:async';

import 'package:edaya_staff/core/browser_stub.dart' as browser;
import 'package:edaya_staff/core/scope.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recorded/tape.dart';
import 'support.dart';

const _address = '/classes/ci-6a/timetable?do=new';

TimeField _start(WidgetTester tester) =>
    tester.widget<TimeField>(find.byKey(const ValueKey('field-start')));

Future<Session> _edit(WidgetTester tester, Tape tape) async {
  final session = await openApp(tester, _address, session: tape.session);
  await idle(tester);
  expect(_start(tester).value, '08:00');
  _start(tester).onChanged('16:32');
  await settle(tester);
  return session;
}

void main() {
  setUp(browser.clearStorage);

  testWidgets('leaving a lesson and choosing Discard clears the draft', (tester) async {
    final tape = Tape('a.kone');
    await _edit(tester, tape);
    await tap(tester, find.text('Today').first);
    await tap(tester, find.text('Keep editing'));
    expect(_start(tester).value, '16:32');
    await tap(tester, find.text('Today').first);
    await tap(tester, find.text('Discard'));
    await idle(tester);
    expect(at(tester), '/dashboard');
    await go(tester, _address);
    expect(_start(tester).value, '08:00');
    expect(tape.sent, isEmpty);
  });

  testWidgets('discarding a lesson to open another cell starts at the selected time', (
    tester,
  ) async {
    final tape = Tape('a.kone');
    await _edit(tester, tape);
    await go(tester, '$_address&on=2026-10-05T10%3A00');
    await tap(tester, find.text('Discard'));
    await idle(tester);
    expect(_start(tester).value, '10:00');
    expect(tape.sent, isEmpty);
  });

  for (final leave in ['Cancel', 'Close', 'Back', 'Sign out']) {
    testWidgets('$leave discards only the restored lesson', (tester) async {
      final tape = Tape('a.kone');
      final session = await _edit(tester, tape);
      const other = {'name': 'Other form'};
      TabDrafts(session).write('new-student', other);
      await openApp(tester, '/dashboard', session: tape.session);
      await go(tester, _address);
      expect(_start(tester).value, '16:32');
      switch (leave) {
        case 'Cancel':
          await tap(tester, find.text('Cancel'));
        case 'Close':
          await tap(tester, find.byTooltip('Close'));
        case 'Back':
          tester.element(find.byType(PanelForm)).nav.back();
          await settle(tester);
        case 'Sign out':
          await tap(tester, find.byIcon(Icons.unfold_more).last);
          await tap(tester, find.text('Sign out'));
      }
      await tap(tester, find.text('Discard'));
      await idle(tester);
      expect(at(tester), switch (leave) {
        'Back' => '/dashboard',
        'Sign out' => startsWith('/login'),
        _ => '/classes/ci-6a/timetable',
      });
      final signedIn = await openApp(tester, _address, session: tape.session);
      await idle(tester);
      expect(_start(tester).value, '08:00');
      expect(TabDrafts(signedIn).read('new-student'), other);
      expect(tape.sent, isEmpty);
    });
  }

  testWidgets('discarding a lesson leaves the same key on another account alone', (tester) async {
    final other = Tape('p.gbe');
    final first = await openApp(tester, '/account', session: other.session);
    const interrupted = {'start': '10:45'};
    TabDrafts(first).write('lesson-ci-6a', interrupted);
    final scope = first.desk;

    final owner = Tape('a.kone');
    final session = await _edit(tester, owner);
    expect(session.desk.schoolId, scope.schoolId);
    expect(session.desk.yearId, scope.yearId);
    expect(session.desk.account.id, isNot(scope.account.id));
    await go(tester, '/dashboard');
    await tap(tester, find.text('Discard'));

    final restored = await openApp(tester, '/account', session: other.session);
    expect(TabDrafts(restored).read('lesson-ci-6a'), interrupted);
    expect(other.sent, isEmpty);
    expect(owner.sent, isEmpty);
  });

  for (final school in [false, true]) {
    testWidgets('discard before changing ${school ? 'school' : 'year'}', (tester) async {
      final tape = Tape('a.kone');
      // The recording includes two memberships but only the first school's catalog.
      late Json catalog;
      var central = false;
      tape.alter = (path, body, answer) {
        if (answer == null && path.endsWith('/message-deliveries/count')) return {'count': 0};
        if (answer == null && path.endsWith('/get-staff-shell-supplement')) {
          return {'classes': [], 'counts': {}, 'definitions': [], 'grades': []};
        }
        if (answer == null && path.endsWith('/class-groups/list')) return [];
        if (path.endsWith('/get-academic-context')) {
          final id = (body as Json).s('schoolId');
          central = id == 'sch-edaya-central';
          if (!central) {
            catalog = answer as Json;
            if (school) return catalog;
          }
          return {
            ...catalog,
            'school': {...catalog.obj('school'), 'id': id},
            'years': [
              if (!central) ...catalog.list('years'),
              {
                ...catalog.list('years').single,
                'schoolId': id,
                // Change only one dimension of the saved draft's scope.
                if (!central) 'id': 'next',
                'name': central ? 'Central year' : 'Next year',
                'status': 'draft',
              },
            ],
          };
        }
        if (central && path.endsWith('/effective-grants')) {
          return {
            ...answer as Json,
            'actorId': 'sch-edaya-central-owner',
            'schoolId': 'sch-edaya-central',
          };
        }
        return null;
      };
      final first = await openApp(tester, '/account', session: tape.session);
      final original = first.desk;
      final destination = school ? original.members.last : original.member;
      final year = school ? original.yearId : 'next';
      await first.restore(selected: destination, yearId: year);
      await idle(tester);
      const other = {'start': '10:45'};
      TabDrafts(first).write('lesson-ci-6a', other);
      await first.restore(selected: original.member, yearId: original.yearId);
      await idle(tester);

      final session = await _edit(tester, tape);
      final drafts = TabDrafts(session);
      await tap(tester, find.text(original.member.label));
      if (school) await tap(tester, find.text(destination.label));
      await tap(tester, find.text(school ? 'Central year' : 'Next year'));
      // Let the confirmation close before the next school's admission returns.
      final admission = Completer<void>();
      tape.hold = admission.future;
      await tap(tester, find.text('Discard'));
      expect(session.work, isNull);
      admission.complete();
      await settle(tester);
      await idle(tester);
      expect(session.desk.yearId, year);
      expect(session.desk.schoolId, destination.school);
      expect(drafts.read('lesson-ci-6a'), other);
      await tap(tester, find.text(session.desk.member.label));
      if (school) await tap(tester, find.text(original.member.label));
      await tap(tester, find.text(original.year!.s('name')));
      await idle(tester);
      expect(session.desk.yearId, original.yearId);
      expect(tape.unknown, isEmpty);
      expect(_start(tester).value, '08:00');
      expect(tape.sent, isEmpty);
    });
  }
}
