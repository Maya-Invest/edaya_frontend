import 'dart:async';
import 'dart:convert';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/support/support_controller.dart';
import 'package:edaya_staff/features/support/support_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

class _Fixture {
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  final loads = <String>[];
  bool anonymous = false,
      owner = true,
      active = true,
      staff = true,
      retry = false,
      mismatch = false,
      grant = false,
      paged = false;
  String grantStatus = 'requested';
  int hoursLeft = 1;
  Completer<void>? pause;
  late final StaffRouter router;
  late final SupportController support;
  http.Response ok(Json body) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {'content-type': 'application/json'},
  );
  Future<http.Response> handle(http.Request req) async {
    final path = req.url.path;
    switch (path) {
      case '/auth/edaya/session':
        if (anonymous) return http.Response('{}', 401);
        return ok({
          'session': {'id': 's', 'userId': 'u'},
          'user': {'id': 'u', 'email': 'synthetic@example.test'},
        });
      case '/auth/edaya/access-token':
        return ok({
          'accessToken': 'test.access.fixture',
          'tokenType': 'Bearer',
          'expiresAt': DateTime.now()
              .add(const Duration(hours: 1))
              .toUtc()
              .toIso8601String(),
        });
      case '/core/authorization/profiles':
        return ok({
          'profiles': [
            {
              'kind': 'teacher',
              'actorId': 'teacher',
              'schoolId': 'elsewhere',
              'schoolName': 'Other',
            },
            if (staff)
              for (final school in ['A', 'B'])
                {
                  'kind': 'staff',
                  'actorId': 'staff$school',
                  'schoolId': school,
                  'schoolName': 'School $school',
                },
          ],
        });
      case '/core/queries/get-academic-context':
        return http.Response('{}', 403);
    }
    if (!path.startsWith('/core/school-administration/support/')) {
      return http.Response('{}', 404);
    }
    final school = req.headers['X-School-Id'];
    expectSync(school, isIn(['A', 'B']));
    expectSync(req.headers['X-Actor-Id'], 'staff$school');
    expectSync(req.headers['X-Actor-Kind'], 'staff');
    expectSync(req.headers['X-Academic-Year-Id'], isNull);
    final body = jsonDecode(req.body) as Json;
    final endpoint = req.url.pathSegments.last;
    if (endpoint == 'context') {
      loads.add('$school');
      await pause?.future;
      return ok({'schoolId': school, 'isOwner': owner, 'active': active});
    }
    if (endpoint == 'list' || endpoint == 'grants') {
      expectSync(body['limit'], 25);
      final offset = body['offset'] as int;
      if (endpoint == 'grants') {
        return ok({
          'items': [
            if (grant)
              {
                'id': 'grant',
                'schoolId': school,
                'operatorId': 'operator',
                'caseId': 'case0',
                'status': grantStatus,
                'revision': 5,
                'expiresAt': DateTime.now()
                    .add(Duration(hours: hoursLeft))
                    .toUtc()
                    .toIso8601String(),
                'actions': ['school.summary'],
              },
          ],
        });
      }
      return ok({
        'items': [
          for (
            var i = offset;
            i < offset + (paged && offset == 0 ? 25 : 1);
            i++
          )
            {
              'id': 'case$i',
              'schoolId': mismatch ? 'Wrong' : school,
              'revision': 3,
              'subject': 'Issue $school $i',
              'description': 'Details here',
              'status': 'open',
              'replies': [
                for (final internal in [true, false])
                  {
                    'internal': internal,
                    'text': internal ? 'Private' : 'Visible',
                    'createdAt': '2026-01-01T12:00:00Z',
                  },
              ],
            },
        ],
      });
    }
    writes.add({...body, 'endpoint': endpoint, 'school': school});
    if (retry) {
      retry = false;
      return http.Response('{}', 503);
    }
    if (endpoint == 'decide-access') {
      grantStatus = body['decision'] == 'approve' ? 'approved' : 'revoked';
    }
    return ok({'id': body['id'] ?? 'created', 'schoolId': school});
  }

  Future<void> mount(
    WidgetTester tester, {
    String route = '/support',
    bool narrow = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(narrow ? 320 : 1179, 860);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (narrow) {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: () => AuthClient(
              baseUrl: 'http://127.0.0.1:14984',
              client: MockClient(handle),
            ),
            initialLocation: route,
          );
          scope.find<SettingsController>().selectLanguage('en');
          if (narrow) scope.find<SettingsController>().setAppearance('dark');
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SupportPage), findsOneWidget);
    support = tester
        .element(find.text('Support'))
        .levit
        .find<SupportController>();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
    expect(support.isClosed, isTrue);
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();

  testWidgets('anonymous and unrelated accounts never read a school', (
    tester,
  ) async {
    for (final anonymous in [true, false]) {
      final f = _Fixture()
        ..anonymous = anonymous
        ..staff = false;
      await f.mount(tester, narrow: true);
      expect(find.text('Account security'), findsOneWidget);
      expect(
        find.text(
          anonymous ? 'Sign in' : 'No school is linked to this staff account.',
        ),
        findsOneWidget,
      );
      expect(f.loads, isEmpty);
      expect(find.byType(TextField), findsNothing);
      await _tap(tester, 'Account security');
      expect(f.router.address.path, '/account/security');
      await f.close(tester);
    }
  });
  testWidgets(
    'new case validates, retries unchanged and clears draft on close',
    (tester) async {
      final f = _Fixture()..retry = true;
      await f.mount(tester, route: '/support?schoolId=B', narrow: true);
      expect(find.text('Issue B 0'), findsOneWidget);
      await _tap(tester, 'New case');
      final editor = tester
          .element(find.byType(AlertDialog))
          .levit
          .find<SupportEditorController>();
      expect(
        tester
            .getSize(
              find
                  .descendant(
                    of: find.byType(AlertDialog),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .width,
        lessThan(320),
      );
      await _tap(tester, 'Send');
      expect(f.writes, isEmpty);
      await tester.enterText(find.byType(TextField).first, '  Help  ');
      await tester.enterText(find.byType(TextField).last, '  My question  ');
      await _tap(tester, 'Send');
      expect(
        find.text('Could not confirm submission. Try again.'),
        findsOneWidget,
      );
      await _tap(tester, 'Send');
      expect(f.writes, hasLength(2));
      expect(f.writes.first, f.writes.last);
      expect(f.writes.first, {
        'endpoint': 'create',
        'school': 'B',
        'subject': 'Help',
        'description': 'My question',
        'requestId': isNotEmpty,
      });
      expect(editor.isClosed, isTrue);
      expect(f.loads, ['B', 'B']);
      await f.close(tester);
    },
  );
  testWidgets('case URL, private replies, revisions and shared paging', (
    tester,
  ) async {
    final f = _Fixture()..paged = true;
    await f.mount(tester, route: '/support?schoolId=B&case=case0');
    expect(find.text('Visible'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('Private'), findsNothing);
    await _tap(tester, 'Reply');
    await tester.enterText(find.byType(TextField), 'Following up');
    await _tap(tester, 'Send');
    expect(f.writes.single, {
      'endpoint': 'reply',
      'school': 'B',
      'id': 'case0',
      'revision': 3,
      'text': 'Following up',
      'requestId': isNotEmpty,
    });
    await _tap(tester, 'Back to cases');
    await _tap(tester, 'Next');
    expect(f.router.address.queryParameters, {'schoolId': 'B', 'offset': '25'});
    expect(find.text('Issue B 25'), findsOneWidget);
    await _tap(tester, 'Previous');
    await _tap(tester, 'Issue B 0');
    expect(f.support.caseId, 'case0');
    await f.close(tester);
  });
  testWidgets(
    'access decisions enforce owner, suspension, expiry and revision',
    (tester) async {
      final f = _Fixture()
        ..grant = true
        ..owner = false;
      await f.mount(tester);
      expect(find.text('Review and approve'), findsNothing);
      expect(find.text('Revoke'), findsNothing);
      f.owner = true;
      f.hoursLeft = -1;
      await f.support.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Expired'), findsOneWidget);
      expect(find.text('Review and approve'), findsNothing);
      f.active = false;
      f.hoursLeft = 1;
      await f.support.refresh();
      await tester.pumpAndSettle();
      expect(find.textContaining('suspended'), findsOneWidget);
      expect(find.text('Review and approve'), findsNothing);
      expect(find.text('Revoke'), findsOneWidget);
      f.active = true;
      await f.support.refresh();
      await tester.pumpAndSettle();
      await _tap(tester, 'Review and approve');
      await _tap(tester, 'Approve');
      await _tap(tester, 'Revoke');
      await _tap(tester, 'Revoke');
      expect(find.text('Revoke'), findsNothing);
      expect(f.writes.map((e) => e['decision']), ['approve', 'revoke']);
      expect(f.writes.first, {
        'endpoint': 'decide-access',
        'school': 'A',
        'id': 'grant',
        'revision': 5,
        'decision': 'approve',
        'requestId': isNotEmpty,
      });
      await f.close(tester);
    },
  );
  testWidgets('switching schools rejects stale and mismatched reads', (
    tester,
  ) async {
    final f = _Fixture();
    await f.mount(tester);
    final pause = Completer<void>();
    f.pause = pause;
    final pending = f.support.refresh();
    await tester.pump();
    f.pause = null;
    f.support.chooseSchool(f.support.members.last);
    await tester.pumpAndSettle();
    pause.complete();
    await pending;
    await tester.pumpAndSettle();
    expect(
      find.text('Issue B 0'),
      findsOneWidget,
      reason: '${f.router.address} ${f.loads} ${f.support.state}',
    );
    expect(find.text('Issue A 0'), findsNothing);
    f.mismatch = true;
    await f.support.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('New case'), findsNothing);
    await f.close(tester);
  });
}
