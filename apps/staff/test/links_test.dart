import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'recorded/tape.dart';
import 'support.dart';

void main() {
  testWidgets('sign-in restores a class, its tab and its filters after reload', (tester) async {
    const old = '/classes/ci-6a/subjects/s1/students?periodId=t1';
    final client = MockClient((request) async => Tape.json({}, 401));
    await openApp(
      tester,
      old,
      session: () => Session(AuthClient(baseUrl: 'http://127.0.0.1:1', client: client)),
    );
    final login = Uri.parse(at(tester));
    expect(login.path, '/login');
    const target = '/classes/ci-6a/teaching/s1/students?periodId=t1';
    expect(login.queryParameters['returnTo'], anyOf(old, target));
    await openApp(tester, login.toString(), session: Tape('a.kone').session);
    expect(at(tester), target);
  });

  for (final route in ['/school/teacher-assignments', '/configuration/tools/teacher-assignments']) {
    testWidgets('$route filters active assignments by teacher, subject and class', (tester) async {
      final tape = Tape('a.kone');
      await openApp(tester, '$route?teacher=ci-t5&class=ci-6a&q=anglais', session: tape.session);
      expect(find.text('Bamba Mme'), findsWidgets);
      expect(find.text('6ème 1 · English'), findsOneWidget);
      expect(find.textContaining('6ème 2 ·'), findsNothing);
      expect(find.textContaining('Sciences'), findsNothing);
      expect(find.text('Touré Mme'), findsNothing);
      expect(tape.unknown, isEmpty);
      await go(tester, '$route?teacher=ci-t1&class=ci-6a&q=anglais');
      expect(find.text('Nothing matches these filters'), findsOneWidget);
      await go(tester, '$route?teacher=ci-t5&class=expired');
      expect(find.text('Nothing matches these filters'), findsOneWidget);
      await go(tester, '$route?teacher=removed&class=ci-6a');
      expect(find.text('Nothing matches these filters'), findsOneWidget);
    });
  }

  testWidgets('assignment selection and reset stay within the current school and year', (
    tester,
  ) async {
    final tape = Tape(
      'a.kone',
      alter: (path, body, answer) {
        if (path.endsWith('/teachers/list') && answer is List) {
          return [
            for (final teacher in answer)
              if (teacher['id'] == 'ci-t1') {...teacher as Map, 'schoolId': 'other'} else teacher,
          ];
        }
        if (path.endsWith('/teacher-assignments/list') && answer is List) {
          return [
            for (final row in answer)
              if (row['teacherId'] == 'ci-t2')
                {...row as Map, 'academicYearId': 'previous'}
              else if (row['teacherId'] == 'ci-t4')
                {...row as Map, 'status': 'ended'}
              else
                row,
          ];
        }
        return null;
      },
    );
    await openApp(
      tester,
      '/school/teacher-assignments?class=ci-6a&q=anglais',
      session: tape.session,
    );
    await tap(tester, find.text('Bamba Mme'));
    expect(find.byTooltip('Next teacher'), findsOneWidget);
    final selected = Uri.parse(at(tester));
    expect(selected.path, '/school/teachers/ci-t5');
    expect(selected.queryParameters, {'view': 'assignments', 'class': 'ci-6a', 'q': 'anglais'});
    await go(tester, '/school/teachers/ci-t5?view=assignments&teacher=ci-t1');
    expect(find.byTooltip('Next teacher'), findsNothing);
    expect(find.text('Nothing matches these filters'), findsOneWidget);
    await tap(tester, find.text('Clear filters'));
    expect(at(tester), '/school/teachers?view=assignments');
    expect(find.text('Bamba Mme'), findsOneWidget);
    expect(find.text('Touré Mme'), findsNothing);
    expect(find.text('Diomandé M.'), findsNothing);
    expect(find.text('Traoré M.'), findsNothing);
    expect(tape.unknown, isEmpty);
  });

  for (final directory in ['students', 'teachers', 'staff', 'guardians']) {
    testWidgets('$directory directory reads respect Svelte sorting and photo filters', (
      tester,
    ) async {
      final students = directory == 'students';
      final tape = Tape(
        'a.kone',
        alter: (path, body, answer) {
          if (path == '/core/directory/$directory') return {'total': 0};
          return null;
        },
      );
      await openApp(
        tester,
        '/school/$directory?sort=name&sortDir=desc${students ? '&photoReview=pending' : ''}#list',
        session: tape.session,
      );
      final request = tape.directoryReads.lastWhere(
        (url) => url.path == '/core/directory/$directory',
      );
      expect(request.queryParameters['sortDir'], 'desc');
      expect(request.queryParameters['sort'], 'name');
      if (students) expect(request.queryParameters['photoReview'], 'pending');
      final current = Uri.parse(at(tester));
      expect(current.fragment, 'list');
      expect(current.queryParameters, {
        'sort': 'name',
        'dir': 'desc',
        if (students) 'photos': 'pending',
      });
    });
  }

  for (final reason in ['wrong role', 'expired', 'revoked']) {
    testWidgets('$reason invitation cannot be accepted', (tester) async {
      final writes = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/session')) return Tape.json({}, 401);
        if (!path.endsWith('/invitation-claims/verify')) {
          writes.add(path);
          return Tape.json({}, 403);
        }
        if (reason == 'revoked') return Tape.json({'code': 'invalid_invitation'}, 400);
        return Tape.json({
          'kind': reason == 'wrong role' ? 'teacher' : 'staff',
          'claim': 'synthetic',
          'expiresAt': reason == 'expired' ? 1 : 4102444800000,
          'action': 'accept',
          'maskedContact': 'a***',
          'schoolName': 'Example',
        });
      });
      await openApp(
        tester,
        '/account_linking/staff/link#token=synthetic-invitation',
        session: () => Session(AuthClient(baseUrl: 'http://127.0.0.1:1', client: client)),
      );
      if (reason == 'expired') {
        await tap(tester, find.text('Accept'));
        expect(find.textContaining('invitation closed'), findsOneWidget);
      } else {
        expect(find.textContaining('wrong or has expired'), findsOneWidget);
      }
      expect(find.text('Accept'), findsNothing);
      expect(find.textContaining('synthetic'), findsNothing);
      expect(writes, isEmpty);
    });
  }

  testWidgets('an old guardian bookmark checks the current grant before opening', (tester) async {
    await openApp(tester, '/school/guardians/g1', session: Tape('p.gbe').session);
    expect(find.text('You do not have access to this page'), findsOneWidget);
    await tap(tester, find.text('Go to Today'));
    expect(at(tester), '/dashboard');
  });

  testWidgets('stale school and year selections never restore earlier grants', (tester) async {
    final tape = Tape('a.kone');
    final session = await openApp(tester, '/school/students', session: tape.session);
    final work = session.desk;
    final previous = work.members.firstWhere((m) => m.school != work.schoolId);
    tape.alter = (path, body, answer) {
      if (path.endsWith('/profiles')) {
        final profiles = (answer as Map)['profiles'] as List;
        return {'profiles': profiles.where((p) => p['schoolId'] == work.schoolId).toList()};
      }
      return null;
    };
    await session.restore(selected: previous, yearId: work.yearId);
    await settle(tester);
    expect(find.textContaining('You can no longer open that school or year'), findsOneWidget);
    expect(session.desk.schoolId, work.schoolId);
    await session.restore(selected: work.member, yearId: 'closed');
    await settle(tester);
    expect(session.desk.yearId, work.yearId);
    tape.alter = (path, body, answer) =>
        path.endsWith('/effective-grants') ? {...answer as Map, 'grants': <Object>[]} : null;
    await session.restore(selected: work.member, yearId: work.yearId);
    await settle(tester);
    expect(find.text('No school is open to this account'), findsOneWidget);
    expect(session.work, isNull);
  });
}
