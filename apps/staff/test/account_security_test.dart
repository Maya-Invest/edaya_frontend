import 'dart:async';
import 'dart:convert';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/features/account_security/account_security_controller.dart';
import 'package:edaya_staff/features/account_security/account_security_page.dart';
import 'package:edaya_staff/features/account_security/verification_controller.dart';
import 'package:edaya_staff/features/account_security/verification_form.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

class _Api {
  Completer<void>? waitForLinkedRefresh;
  final linkedRefreshStarted = Completer<void>();
  String user = 'u';
  bool promoted = false,
      failSecurity = false,
      requireVerification = false,
      enrolled = false,
      linked = false;
  final paths = <String>[];
  final app = LevitScopeLifecycleController();
  final email = 'qa.staff@example.test';
  AuthClient client() => AuthClient(
    baseUrl: 'http://127.0.0.1:14986',
    client: MockClient((req) async {
      final path = req.url.path;
      paths.add(path);
      http.Response json(Map<String, dynamic> data, [int status = 200]) =>
          http.Response(
            jsonEncode(data),
            status,
            headers: {'content-type': 'application/json'},
          );
      switch (path) {
        case '/auth/edaya/access-token':
          return json({
            'accessToken': 'test.access.fixture',
            'tokenType': 'Bearer',
            'expiresAt': DateTime.now()
                .add(const Duration(hours: 1))
                .toUtc()
                .toIso8601String(),
          });
        case '/core/authorization/profiles':
          return json({'profiles': []});
        case '/core/authorization/effective-grants':
          return json({}, 403);
        case '/auth/edaya/session':
          return json({
            'session': {'id': 's', 'userId': user},
            'user': {'id': user, 'email': email},
            'account': {
              'id': user,
              'identifiers': [
                {
                  'id': 'a',
                  'kind': 'email',
                  'value': email,
                  'messagingPrimary': !promoted,
                  'recoveryEligible': true,
                },
                {
                  'id': 'b',
                  'kind': 'email',
                  'value': 'secondary@example.test',
                  'messagingPrimary': promoted,
                  'recoveryEligible': false,
                },
                if (linked)
                  {
                    'id': 'c',
                    'kind': 'email',
                    'value': 'linked@example.test',
                    'messagingPrimary': false,
                    'recoveryEligible': true,
                  },
              ],
            },
          });
        case '/auth/edaya/security':
          if (linked && waitForLinkedRefresh != null) {
            linkedRefreshStarted.complete();
            await waitForLinkedRefresh!.future;
          }
          if (failSecurity) return json({'code': 'offline'}, 503);
          return json({'totpEnabled': enrolled, 'totpRequired': false});
        case '/auth/edaya/identifiers/messaging-primary':
          if (requireVerification) {
            return json({'code': 'reauthentication_required'}, 401);
          }
          expect(jsonDecode(req.body)['identifierId'], 'b');
          promoted = true;
          return json({});
        case '/auth/edaya/terms':
          return json({'enforced': false, 'document': null});
        case '/auth/edaya/methods':
          return json({
            'methods': [
              {'kind': 'email', 'available': true},
            ],
          });
        case '/auth/edaya/identifiers/start':
          final input = jsonDecode(req.body);
          expect(input['recoveryEligible'], isTrue);
          expect(input['value'], 'linked@example.test');
          return json({'challenge': 'synthetic'});
        case '/auth/edaya/otp/verify':
          expect(jsonDecode(req.body)['challenge'], 'synthetic');
          linked = true;
          return json({'state': 'linked'});
        case '/auth/edaya/totp/enroll':
          return json({
            'challenge': 'synthetic-enroll',
            'secret': 'synthetic-secret',
          });
        case '/auth/edaya/totp/confirm':
          expect(jsonDecode(req.body)['challenge'], 'synthetic-enroll');
          enrolled = true;
          return json({
            'user': {'id': user},
            'token': 'mock-token',
            'recoveryCodes': ['synthetic-recovery'],
          });
        default:
          return json({}, 404);
      }
    }),
  );
  Future<AccountSecurityController> open(
    WidgetTester tester, {
    String query = '',
  }) async {
    await tester.pumpWidget(
      LScope(
        lifecycle: app,
        configure: (scope) => configureStaff(
          scope,
          createAuth: client,
          initialLocation: '/account/security$query',
        ),
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
    final scope = tester.element(find.byType(Scaffold)).levit;
    expect(scope.find<StaffSession>().work, isNull);
    expect(find.byType(AccountSecurityPage), findsOneWidget);
    return scope.find<AccountSecurityController>();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      app,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  for (final (query, expected) in [
    ('?return=onboarding&step=2', '/onboarding?step=2'),
    ('?return=onboarding&step=8', '/onboarding?step=3'),
    ('?return=onboarding&step=1&other=drop', '/onboarding?step=1'),
    ('?return=support', '/support'),
    ('?return=https://example.test', '/onboarding?step=3'),
  ]) {
    testWidgets(
      'security close without school restores $expected from $query',
      (tester) async {
        final api = _Api();
        final c = await api.open(tester, query: query);
        final scope = tester.element(find.byType(Scaffold)).levit;
        final router = scope.find<StaffRouter>();
        final session = scope.find<StaffSession>();
        expect(session.admission.value, Admission.onboarding);
        session.setup!.reached = 3;
        expect(c.canClose, isTrue);
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(router.address.toString(), expected);
        expect(c.isClosed, isTrue);
        await api.close(tester);
      },
    );
  }
  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'security without school fits at $width and protects recovery',
      (tester) async {
        tester.view.physicalSize = Size(width, 840);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        if (width == 320) {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        final api = _Api();
        final c = await api.open(tester);
        expect(find.text(api.email), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        final methods = c.access!.methods;
        expect(c.canUnlink(methods.first), isFalse);
        expect(c.canPromote(methods.last), isTrue);
        await c.promote(methods.last);
        await tester.pumpAndSettle();
        expect(c.access!.methods.last.primary, isTrue);
        expect(
          api.paths.where((p) => p.endsWith('/messaging-primary')),
          hasLength(1),
        );
        await api.close(tester);
        expect(c.isClosed, isTrue);
      },
    );
  }

  testWidgets(
    'unlink query never writes on entry and cannot remove sole recovery contact',
    (tester) async {
      final api = _Api();
      final c = await api.open(tester, query: '?unlink=a&return=profile');
      expect(c.removal?.id, 'a');
      await c.unlink();
      expect(api.paths.any((p) => p.endsWith('/unlink')), isFalse);
      c.cancel();
      await tester.pumpAndSettle();
      final router = tester
          .element(find.byType(Scaffold))
          .levit
          .find<StaffRouter>();
      expect(router.location.value.uri.queryParameters, {'return': 'profile'});
      expect(c.removal, isNull);
      c.requestRemoval(c.access!.methods.last);
      await tester.pumpAndSettle();
      expect(c.removal?.id, 'b');
      expect(api.paths.any((p) => p.endsWith('/unlink')), isFalse);
      await api.close(tester);
    },
  );

  testWidgets('changed session invalidates identifiers before another write', (
    tester,
  ) async {
    final api = _Api();
    final c = await api.open(tester);
    final stale = c.access!.methods.last;
    api.user = 'different';
    await c.load();
    await tester.pumpAndSettle();
    expect(c.error, SecurityError.changed);
    expect(c.access, isNull);
    expect(find.text(api.email), findsNothing);
    await c.promote(stale);
    expect(api.promoted, isFalse);
    await api.close(tester);
  });

  testWidgets(
    'dirty exit confirmation guards route changes and releases once discarded',
    (tester) async {
      final api = _Api();
      final c = await api.open(tester);
      final router = tester
          .element(find.byType(Scaffold))
          .levit
          .find<StaffRouter>();
      c.link();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('link-contact')),
        'draft@example.test',
      );
      router.open(Uri(path: '/support'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      expect(router.address.path, '/account/security');
      expect(c.dirty, isTrue);
      router.open(Uri(path: '/support'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abandonner'));
      await tester.pumpAndSettle();
      expect(c.isClosed, isTrue);
      expect(router.address.path, '/support');
      await api.close(tester);
    },
  );

  testWidgets('saved action retries only the failed read', (tester) async {
    final api = _Api();
    final c = await api.open(tester);
    api.failSecurity = true;
    await c.promote(c.access!.methods.last);
    await tester.pumpAndSettle();
    expect(c.error, SecurityError.saved);
    api.failSecurity = false;
    await c.retry();
    await tester.pumpAndSettle();
    expect(c.access!.methods.last.primary, isTrue);
    expect(
      api.paths.where((p) => p.endsWith('/messaging-primary')),
      hasLength(1),
    );
    await api.close(tester);
  });

  testWidgets(
    'reauthentication does not automatically repeat a primary change',
    (tester) async {
      final api = _Api()..requireVerification = true;
      final c = await api.open(tester);
      await c.promote(c.access!.methods.last);
      await tester.pumpAndSettle();
      expect(find.byType(ReauthenticationForm), findsOneWidget);
      await c.reauthenticated();
      await tester.pumpAndSettle();
      expect(c.step, SecurityStep.methods);
      expect(
        api.paths.where((p) => p.endsWith('/messaging-primary')),
        hasLength(1),
      );
      await api.close(tester);
    },
  );

  for (final enroll in [false, true]) {
    testWidgets(
      enroll
          ? 'enrollment secrets require reveal and acknowledgment'
          : 'link uses a scoped challenge and refreshes contacts',
      (tester) async {
        final api = _Api();
        final c = await api.open(tester);
        if (enroll) {
          c.enroll();
        } else {
          c.link();
        }
        await tester.pumpAndSettle();
        final form = tester
            .element(find.byKey(const Key('security-submit')))
            .levit
            .find<VerificationController>();
        if (!enroll) {
          form.changeContact('linked@example.test');
          form.changeRecovery(true);
        }
        await form.submit();
        await tester.pumpAndSettle();
        expect(form.sent, isTrue);
        if (enroll) {
          expect(form.secret, isNull);
          form.reveal();
          expect(form.secret, 'synthetic-secret');
        }
        form.code.text = '123456';
        if (!enroll) api.waitForLinkedRefresh = Completer<void>();
        final submitted = form.submit();
        if (!enroll) {
          await api.linkedRefreshStarted.future;
          await tester.pump();
          await tester.pump();
          expect(find.byType(VerificationForm), findsNothing);
          expect(c.busy, isTrue);
          api.waitForLinkedRefresh!.complete();
        }
        await submitted;
        await tester.pumpAndSettle();
        if (enroll) {
          expect(form.codes, isNull);
          expect(form.finished, isTrue);
          form.reveal();
          expect(form.codes, 'synthetic-recovery');
          await form.submit();
          await tester.pumpAndSettle();
          expect(c.access!.enrolled, isTrue);
        } else {
          expect(find.text('linked@example.test'), findsOneWidget);
          expect(form.delivery.isClosed, isTrue);
        }
        expect(form.isClosed, isTrue);
        await api.close(tester);
      },
    );
  }
}
