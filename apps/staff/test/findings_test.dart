import 'dart:async';
import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/core/json.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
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
}
