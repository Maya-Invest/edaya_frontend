import 'dart:async';
import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/core/json.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:edaya_staff/features/setup/levels.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart' show TextField;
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
                },
            ],
          },
      ],
      'counts': {'blocked': 4 - taken.length, 'pending': taken.length},
    };
    tape.alter = (path, body, _) {
      if (path.endsWith('/imports/detail')) return detail();
      if (path.endsWith('/imports/candidates')) {
        final row = (body! as Json)['rowId'];
        return {
          'revision': revision,
          'candidates': [
            {'id': '$row-1', 'name': row},
            if (row == 'art') {'id': 'art-2', 'name': row},
          ],
        };
      }
      if (path.endsWith('/imports/resolve')) {
        final Json sent = body! as Json;
        expect(sent['revision'], revision);
        taken[sent['rowId'] as String] = sent['targetId'];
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
    expect(find.textContaining('One row still needs you'), findsOneWidget);
  });
}
