import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/core/browser.dart';
import 'package:edaya_staff/core/json.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:edaya_staff/features/attendance/writer.dart';
import 'package:edaya_staff/features/setup/levels.dart';
import 'package:edaya_staff/features/tools/import_kind.dart';
import 'package:edaya_staff/features/tools/import_text.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart' show SizedBox, TextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'recorded/tape.dart';
import 'support.dart';

/// What the full-year walkthrough found in the running application.
void main() {
  testWidgets('a page reloaded during set-up waits for the account, then opens', (tester) async {
    final account = Completer<void>();
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/edaya/session')) {
        await account.future;
        return Tape.json({
          'user': {
            'id': 'founder',
            'name': 'Awa',
            'email': 'awa@school.test',
            'emailVerified': true,
          },
          'session': {
            'id': 's1',
            'userId': 'founder',
            'expiresAt': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
          },
        });
      }
      if (path.contains('profiles')) return Tape.json({'profiles': const <Object>[]});
      if (path.startsWith('/core/')) return Tape.json({'code': 'forbidden'}, 403);
      return Tape.json({
        'accessToken': 'recorded.test.token',
        'tokenType': 'Bearer',
        'expiresAt': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
      });
    });
    await openApp(
      tester,
      '/onboarding',
      session: () => Session(AuthClient(baseUrl: 'http://127.0.0.1:1', client: client)),
    );
    expect(find.text('You need an invitation'), findsNothing);
    account.complete();
    await idle(tester);
    expect(find.text('You need an invitation'), findsOneWidget);
  });

  testWidgets('a class marked at each lesson lists its rolls, and the missing ones', (
    tester,
  ) async {
    final asked = <String>[];
    final tape = Tape('a.kone');
    tape.alter = (path, body, answer) {
      if (path.endsWith('/attendance-sheets/list')) {
        asked.addAll([...((body! as Json)['id'] as Json)[r'$in'] as List].cast<String>());
        return [
          {'id': asked.first, 'status': 'submitted'},
        ];
      }
      if (path.endsWith('/attendance-records/list')) {
        return [
          {'id': 'm1', 'sheetId': asked.first, 'studentId': 'x', 'status': 'absent'},
          {'id': 'm2', 'sheetId': asked.first, 'studentId': 'y', 'status': 'late'},
        ];
      }
      final text = jsonEncode(answer);
      return text.contains('"attendanceMode":"daily"')
          ? jsonDecode(text.replaceAll('"attendanceMode":"daily"', '"attendanceMode":"session"'))
          : null;
    };
    await openApp(tester, '/classes/ci-6a/attendance?week=2026-09-14', session: tape.session);
    await idle(tester);
    expect(find.text('No day recorded yet'), findsNothing);
    expect(find.widgetWithText(StatusPill, 'Sent'), findsOneWidget);
    expect(find.widgetWithText(StatusPill, 'No roll'), findsWidgets);
  });

  testWidgets('posts to fill are named, class by class', (tester) async {
    final tape = Tape('a.kone');
    await openApp(tester, '/dashboard?focus=teachers', session: tape.session);
    await idle(tester);
    expect(find.text('To fill'), findsOneWidget);
    expect(find.text('Fine'), findsNothing);
  });

  testWidgets('several levels are typed one per line', (tester) async {
    expect(levelLines('Cinquième, 5ème\n\n  Quatrième \n,x'), [
      (name: 'Cinquième', short: '5ème'),
      (name: 'Quatrième', short: 'Quatrième'),
    ]);
    final sent = <Json>[];
    final tape = Tape('a.kone');
    tape.alter = (path, body, answer) {
      if (path.endsWith('/configure-grade-level')) sent.add(body! as Json);
      return null;
    };
    await openApp(
      tester,
      '/configuration/structure/details?do=new&on=several',
      session: tape.session,
    );
    await idle(tester);
    expect(find.text('Add these levels'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'Atelier, AT\nAtelier');
    await tester.pump();
    await tester.tap(find.text('Add these levels'));
    await idle(tester);
    expect(find.text('Atelier is already there.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('records found once are taken together, people never', (tester) async {
    const school = 'sch-edaya-ci-cocody';
    var revision = 1;
    final kinds = {'maths': 'subjects', 'music': 'subjects', 'art': 'subjects', 'awa': 'students'};
    final taken = <String, Object?>{};
    var requests = 0;
    final tape = Tape('a.kone');
    Json detail() => {
      'batch': {
        'id': 'b1',
        'schoolId': school,
        'createdByStaffId': 'ci-st8',
        'createdBySubjectId': 'MubBTW-sufnID1SuR8pcExMo2ewUy9WrTGmqVbp9BVI',
        'revision': revision,
        'academicYearId': '2026-ci',
        'defaultOnExisting': 'M',
        'state': 'validated',
      },
      'files': [
        for (final kind in kinds.values.toSet())
          {
            'schoolId': school,
            'batchId': 'b1',
            'type': kind,
            'fileId': kind,
            'revision': 1,
            'fileName': '$kind.xlsx',
          },
      ],
      'rows': [
        for (final (i, MapEntry(:key, :value)) in kinds.entries.indexed)
          {
            'id': key,
            'batchId': 'b1',
            'schoolId': school,
            'type': value,
            'source': {'fileId': value, 'row': i + 2},
            'raw': {'name': key},
            'outcome': taken.containsKey(key) ? 'pending' : 'blocked',
            'issues': [
              if (!taken.containsKey(key))
                {
                  'code': 'IMPORT_TARGET_DECISION_REQUIRED',
                  'severity': 'error',
                  'column': 'target',
                  'candidates': ['$key-1', if (key == 'art') 'art-2'],
                },
            ],
          },
      ],
      'counts': {'blocked': 4 - taken.length, 'pending': taken.length},
    };
    tape.alter = (path, body, _) {
      if (path.endsWith('/imports/detail')) return detail();
      if (path.endsWith('/imports/resolve')) {
        final Json sent = body! as Json;
        expect(sent['revision'], revision);
        requests++;
        for (final row in (sent['rows'] as List).cast<Json>()) {
          expect((row['field'], row['decision']), ('target', 'update'));
          taken[row['rowId'] as String] = row['targetId'];
        }
        revision++;
        return detail();
      }
      return null;
    };
    await openApp(tester, '/configuration/tools/imports/b1', session: tape.session);
    await idle(tester);
    expect(find.text('3 rows look like records the school already has.'), findsOneWidget);
    await tester.tap(find.text('Update the records found'));
    await idle(tester);
    expect(taken, {'maths': 'maths-1', 'music': 'music-1'});
    // However many rows there are, the whole import comes back once.
    expect(requests, 1);
    expect(find.textContaining('One row still needs you'), findsOneWidget);
  });

  test('the office calls a roll by family name, whatever the accents', () {
    final call = AttendanceCall(const Occurrence.lesson('c', 'l'), {
      'key': 'lesson:l',
      'submitted': false,
      'version': 0,
      'records': <Json>[],
      'entries': <Json>[],
      'students': [
        {'id': '1', 'firstName': 'Ada', 'lastName': 'Tchéouina'},
        {'id': '2', 'firstName': 'Zoé', 'lastName': 'Éboué'},
        {'id': '3', 'firstName': 'Bob', 'lastName': 'Tchéouéli'},
        {'id': '4', 'firstName': 'Ali', 'lastName': 'Éboué'},
      ],
    });
    expect([for (final s in call.students) s.id], ['4', '2', '3', '1']);
  });

  testWidgets('the planner names what it cannot place and offers the way out', (tester) async {
    final rules = <bool>[];
    final tape = Tape(
      'a.kone',
      onCommand: (sent) async {
        final strict = (sent.body['options'] as Json)['enforceWorkloadFulfillment'] as bool;
        rules.add(strict);
        final group = (sent.body['classGroupIds'] as List).first;
        return Tape.json({
          'academicYearId': sent.body['academicYearId'],
          'revision': 'r${rules.length}',
          'skippedClassGroupIds': <String>[],
          'classGroups': [
            {
              'classGroupId': group,
              'sessions': [
                {'id': 's1', 'startsAt': '2026-09-14T08:00:00Z'},
              ],
              'unmetWorkloads': [
                {
                  'classSubjectId': 'ci-cs-6a-fr',
                  'weekKey': '2027-06-28',
                  'placed': 1,
                  'required': 4,
                },
              ],
            },
          ],
        });
      },
    );
    tape.alter = (path, body, answer) {
      if (path.endsWith('/teacher-assignments/list')) return const <Json>[];
      if (!path.endsWith('/class-subjects/list') || answer is! List) return null;
      return [
        for (final row in answer.cast<Json>())
          if (row.id == 'ci-cs-6a-fr')
            {...row, 'periodsPerWeek': null, 'coefficient': 3.4}
          else
            row,
      ];
    };
    const page = '/configuration/tools/timetables';
    await openApp(tester, page, session: tape.session);
    await idle(tester);
    await tester.tap(find.text('6ème 1'));
    await idle(tester);
    // The server would give this subject four lessons, so the box says four.
    expect(find.textContaining('0 leaves a subject out.'), findsOneWidget);
    expect(find.widgetWithText(TextField, '4'), findsWidgets);
    await go(tester, '$page?step=review');
    expect(find.text('Decide first about the subjects named above.'), findsOneWidget);
    await tester.tap(find.text('Place without a teacher'));
    await idle(tester);
    expect(find.text('Decide first about the subjects named above.'), findsNothing);
    await tester.tap(find.textContaining('Propose'));
    await idle(tester);
    expect(find.textContaining('Your rule asks for every lesson.'), findsOneWidget);
    await tester.tap(find.text('Accept without them'));
    await idle(tester);
    expect(find.textContaining('Your rule asks for every lesson.'), findsNothing);
    expect(rules, [true, false]);
  });

  test('a file says what it holds by its name', () {
    expect(kindOfFile('teacher-assignments.xlsx'), ImportKind.assignments);
    expect(kindOfFile('teachers.xlsx'), ImportKind.teachers);
    expect(kindOfFile('Élèves 2026-2027.csv'), ImportKind.students);
    expect(kindOfFile('matieres.xlsx'), ImportKind.subjects);
    expect(kindOfFile('Matières de chaque classe.xlsx'), ImportKind.offerings);
    expect(kindOfFile('studentsold.xlsx'), isNull);
    expect(kindOfFile('liste.xlsx'), isNull);
    PickedFile file(String name) => (name: name, type: '', bytes: Uint8List(1));
    final several = [file('classes.xlsx'), file('liste.xlsx')];
    expect(
      [for (final f in several) kindFor(f, ImportKind.students, several)],
      [ImportKind.classes, ImportKind.students],
    );
    // One file alone is what the person said.
    expect(kindFor(several.first, ImportKind.students, [several.first]), ImportKind.students);
  });

  testWidgets('guardians keep their children in view beside an open record', (tester) async {
    await openApp(tester, '/school/guardians', session: Tape('a.kone').session);
    await idle(tester);
    expect(find.text('Children'), findsOneWidget);
    await go(tester, '/school/guardians/ci-g16');
    expect(find.text('Children'), findsNothing);
    expect(find.textContaining(' · 6ème 1'), findsWidgets);
  });

  testWidgets('a profile asks where it applies until the person has a place', (tester) async {
    final tape = Tape('a.kone');
    await openApp(tester, '/school/staff/ci-st5?view=rights&do=profile', session: tape.session);
    await idle(tester);
    await tester.tap(find.text('Choose'));
    await idle(tester);
    await tester.tap(find.text('Comptabilité'));
    await idle(tester);
    expect(find.text('Where it applies: classes, levels, subjects or students'), findsOneWidget);
    expect(find.text('Where they work'), findsNothing);
    await tester.tap(find.text('See what changes'));
    await idle(tester);
    expect(find.text('Choose where it applies.'), findsOneWidget);
    expect(tape.sent, isEmpty);
  });

  testWidgets('a level without a class has no average to work out', (tester) async {
    for (final used in [true, false]) {
      final tape = Tape('a.kone');
      tape.alter = (path, body, answer) {
        if (answer is Json && answer['grades'] is List && !used) {
          return {...answer, 'classes': const <Json>[]};
        }
        if (!path.endsWith('/grade-levels/list') || answer is! List) return null;
        return [
          for (final row in answer.cast<Json>())
            {
              ...row,
              'gradingPolicies': [
                for (final policy in row.list('gradingPolicies')) {...policy, 'status': 'updating'},
              ],
            },
        ];
      };
      await openApp(tester, '/configuration/structure/details?id=ci-gl-6', session: tape.session);
      await idle(tester);
      expect(
        find.text('Averages are being worked out again with this scale.'),
        used ? findsOneWidget : findsNothing,
      );
      // The page asks again every five seconds while averages are worked out.
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an absence nobody explained is not called unmarked', (tester) async {
    for (final (state, said) in [('none', findsNothing), ('pending', findsOneWidget)]) {
      final tape = Tape('a.kone');
      tape.alter = (path, body, answer) => !path.endsWith('/get-attendance-call')
          ? jsonDecode(jsonEncode(answer).replaceAll('"session"', '"daily"'))
          : {
              ...answer! as Json,
              'submitted': true,
              'records': [
                {
                  'id': 'r1',
                  'studentId': 'ci-s1',
                  'status': 'absent',
                  'justificationStatus': state,
                  'workflowVersion': 1,
                },
              ],
            };
      await openApp(tester, '/classes/ci-6a/attendance', session: tape.session);
      await idle(tester);
      await tester.tap(find.text('Monday, September 21, 2026'));
      await idle(tester);
      expect(find.text('Reason'), findsOneWidget);
      // The day itself, in the list. The student has no such word.
      expect(find.text('Not marked'), findsOneWidget);
      expect(find.widgetWithText(StatusPill, 'To review'), said);
    }
  });
}
