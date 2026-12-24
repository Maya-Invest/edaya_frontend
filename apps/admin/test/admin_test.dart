import 'dart:async';
import 'dart:convert';

import 'package:edaya_admin/app/admin_app.dart' show AdminRouter;
import 'package:edaya_admin/main.dart';
import 'package:edaya_admin/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

import '../../../tooling/flutter_integration/route_inventory.dart';

Json identity([Iterable<String>? permissions]) => {
  'kind': 'platform',
  'actorId': 'a',
  'email': 'operator@edaya.test',
  'permissions': (permissions ?? permissionLabels.keys).toList(),
};
AuthClient account() => AuthClient(
  baseUrl: 'http://localhost:9999',
  client: MockClient(
    (req) async => http.Response(
      jsonEncode(switch (req.url.path.split('/').last) {
        'security' => {'totpEnabled': true, 'totpRequired': false},
        'methods' => {
          'methods': [
            {'kind': 'email', 'available': true},
          ],
        },
        'terms' => {'enforced': false, 'document': null},
        _ => {
          'session': {'id': 's', 'userId': 'u'},
          'user': {'id': 'u', 'email': 'operator@edaya.test'},
        },
      }),
      200,
    ),
  ),
);

class Fixture implements Transport {
  Fixture({this.permissions, this.admit, this.lookup});
  final Future<Json>? lookup;
  final List<String>? permissions;
  final Future<Json> Function()? admit;
  final paths = <String>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    expect(options!.headers, {'X-Actor-Kind': 'platform'});
    if (path.endsWith('/me') && admit != null) return await admit!() as T;
    if (path.endsWith('/schools/lookup') && lookup != null) {
      return await lookup! as T;
    }
    final Object data = switch (path) {
      '/core/platform/me' => identity(permissions),
      '/core/platform-users' => [
        {
          'id': 'a',
          'email': 'operator@edaya.test',
          'isActive': true,
          'permissions': ['PLATFORM_USER_READ'],
        },
      ],
      '/core/platform/metrics/overview' => {
        'attention': {'jobs': 1, 'schools': 1, 'support': 1},
        'metrics': {
          'schools': 3,
          'invitationCohort': {
            'issued': 0,
            'converted': 0,
            'onboardingCompleted': 0,
          },
        },
      },
      '/core/platform/metrics/deliveries' => {
        'daily': [],
        'from': '2026-11-01',
        'to': '2026-11-08',
      },
      _ => {'items': <Json>[]},
    };
    return data as T;
  }
}

void main() {
  test('MFA enabled and required are independent', () async {
    final client = account();
    final state = (await client.security()).data!;
    expect(state.totpEnabled, isTrue);
    expect(state.totpRequired, isFalse);
    expect((await client.authenticatorEnabled()).data, isTrue);
  });

  testWidgets(
    '[admin.routes] Admission waits for the operator and permits retry after service failure',
    (tester) async {
      final admission = Completer<Json>();
      var calls = 0;
      final fixture = Fixture(
        admit: () async => ++calls == 1 ? admission.future : identity(),
      );
      await tester.pumpWidget(
        LScope(
          configure: (scope) {
            final session = scope.put(
              () => AdminSession(account(), transport: fixture),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: const AdminApp(initialLocation: '/users'),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      reportRouteInventory(
        tester
            .element(find.byType(Scaffold).first)
            .levit
            .find<AdminRouter>()
            .router,
      );
      expect(fixture.paths, ['/core/platform/me']);
      admission.completeError(ApiError(503, {}));
      await tester.pumpAndSettle();
      expect(find.text('Unable to verify access'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Add operator'), findsOneWidget);
      expect(calls, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Enforced terms block OTP until the current document is accepted',
    (tester) async {
      final requests = <Json>[];
      final auth = AuthClient(
        baseUrl: 'http://localhost:9999',
        client: MockClient((request) async {
          final endpoint = request.url.path.split('/').last;
          if (endpoint == 'start') {
            requests.add(jsonDecode(request.body) as Json);
            return http.Response('{"code":"unavailable"}', 503);
          }
          return http.Response(
            jsonEncode(switch (endpoint) {
              'methods' => {
                'methods': [
                  {'kind': 'email', 'available': true},
                ],
              },
              'terms' => {
                'enforced': true,
                'document': {
                  'locale': 'en',
                  'version': 'v1',
                  'documentHash': 'test',
                  'title': 'Terms',
                  'status': 'published',
                  'sections': [
                    {
                      'heading': 'Test',
                      'paragraphs': ['Test terms'],
                    },
                  ],
                },
              },
              _ => {'session': null},
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        LScope(
          configure: (scope) {
            final session = scope.put(
              () => AdminSession(auth, transport: Fixture()),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: const AdminApp(initialLocation: '/login'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'fixture@edaya.test');
      final submit = find.widgetWithText(FilledButton, 'Continue');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(find.text('I accept the terms'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(requests.single['termsAcceptance'], {
        'version': 'v1',
        'locale': 'en',
        'accepted': true,
      });
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('only local, non-login destinations survive admission', () {
    for (final v in [
      '/%2fexternal.test',
      '/%5cexternal.test',
      '/LOGIN',
      '//external.test',
      'https://external.test',
      '/login?returnTo=/',
      '/\\other',
      '/%2e%2e//other',
    ]) {
      expect(safeReturn(v), '/');
    }
    expect(safeReturn('/users?q=abc&operator=d'), '/users?q=abc&operator=d');
  });
  test('Section merges cannot overwrite other settings or Spark', () {
    expect(settingsSections, hasLength(7));
    final notifications = settingsSections.singleWhere(
      (section) => section['id'] == 'notifications',
    );
    expect(
      mergeSettings(
        {'notifySms': false},
        {'notifySms': true, 'notifyWhatsapp': true},
        notifications,
      )['notifySms'],
      isFalse,
    );
    final snapshot = {
      'revision': 1,
      'initializedAt': 'x',
      'sparkEnabled': false,
      'notifySms': true,
      'accountInvitationsEnabled': true,
    };
    expect(
      mergeSettings(snapshot, {
        'accountInvitationsEnabled': false,
        'sparkEnabled': true,
        'notifySms': false,
      }, settingsSections.first),
      {
        'accountInvitationsEnabled': false,
        'sparkEnabled': false,
        'notifySms': true,
      },
    );
  });
  test(
    'UTC filters reject invalid dates and preserve precise trend bounds',
    () {
      expect(
        filters({
          'from': '2026-02-30',
          'to': '2026-10-02',
          'until': '2026-10-02T15:30:00Z',
          'outcome': 'wrong',
        }, 'notifications'),
        {'to': '2026-10-02T15:30:00.000Z'},
      );
    },
  );
  test(
    'Uncertain mutations reuse the ID and suppress concurrent and late replies',
    () async {
      final action = Mutation(), actor = Operator.fromJson(identity());
      final ids = <String>[];
      final reply = Completer<Json>();
      bool current = true;
      Future<Json?> call() =>
          action.run(actor, 'update', {'revision': 3}, (m) async {
            ids.add(m['requestId']);
            if (ids.length == 1) throw ApiError(500, {});
            return reply.future;
          }, () => current);
      await expectLater(call(), throwsA(isA<ApiError>()));
      final pending = call();
      expect(await call(), isNull);
      current = false;
      reply.complete({'secret': 'test'});
      expect(await pending, isNull);
      expect(ids, hasLength(2));
      expect(ids.first, ids.last);
    },
  );
  test(
    'A stale operator response cannot restore a signed-out session',
    () async {
      final scope = LevitTestScope();
      final answer = Completer<Json>();
      final session = scope.put(
        () => AdminSession(
          account(),
          transport: Fixture(admit: () => answer.future),
        ),
      );
      final pending = session.restore();
      await Future<void>.delayed(Duration.zero);
      await session.logout();
      answer.complete(identity());
      await pending;
      expect(session.status, Admission.anonymous);
      expect(session.actor, isNull);
      await scope.close();
    },
  );
  for (final status in [401, 403, 503]) {
    test('Operator admission failure $status', () async {
      final scope = LevitTestScope();
      final session = scope.put(
        () => AdminSession(
          account(),
          transport: Fixture(admit: () async => throw ApiError(status, {})),
        ),
      );
      await session.restore();
      expect(
        session.status,
        status == 503 ? Admission.error : Admission.restricted,
      );
      await scope.close();
    });
  }
  for (final route in [
    ...menu.map((i) => i.$1),
    '/tenants?tab=invitations',
    '/operations?tab=accounts',
    '/operations?tab=jobs',
    '/support?tab=access',
    '/settings?tab=schools',
    '/organizations',
    '/billing',
  ]) {
    testWidgets('Authorized route $route at desktop and mobile widths', (
      tester,
    ) async {
      final fixture = Fixture();
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpWidget(
        LScope(
          configure: (scope) {
            final session = scope.put(
              () => AdminSession(account(), transport: fixture),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: AdminApp(initialLocation: route),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Workspace), findsOneWidget);
      expect(find.textContaining('Request failed'), findsNothing);
      expect(fixture.paths.first, '/core/platform/me');
      if (route == '/users') {
        await tester.tap(find.text('Add operator'));
        await tester.pumpAndSettle();
        expect(find.byType(Editor), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      }
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('Restricted deep link cannot query operators', (tester) async {
    final fixture = Fixture(permissions: ['PLATFORM_NOTIFICATION_LOG_READ']);
    await tester.pumpWidget(
      LScope(
        configure: (scope) {
          final session = scope.put(
            () => AdminSession(account(), transport: fixture),
          );
          unawaited(session.restore());
        },
        child: const AdminApp(initialLocation: '/users'),
      ),
    );
    await tester.pumpAndSettle();
    expect(fixture.paths, ['/core/platform/me']);
    expect(find.byType(Workspace), findsNothing);
  });
}
