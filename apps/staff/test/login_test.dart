import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/features/login/login_controller.dart';
import 'package:edaya_staff/features/login/login_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();

  test('login address drops secrets, stale proof steps and unknown panels', () {
    final address = Uri.parse(
      '/login?email=user&otp=123&stage=code&panel=signup&portal=teacher&method=phone-otp&password=p#token',
    );
    expect(
      canonicalLogin(address).toString(),
      '/login?portal=teacher&panel=signup&method=phone-otp',
    );
    expect(
      canonicalLogin(
        Uri.parse('/login?portal=admin&panel=other&method=password'),
      ).toString(),
      '/login',
    );
  });

  test(
    'linking aliases retain encoded identity and issuer without untrusted extras',
    () {
      final link = linkingTarget(
        Uri.parse('/account_linking/staff/abc%2Fdef?b=0&foo=bad'),
      )!;
      expect(link.toString(), '/invite/staff/abc%2Fdef?b=0');
      expect(
        linkingTarget(
          Uri.parse('/account_linking/school-creation/link?b=1#token=opaque'),
        )!.toString(),
        '/invite/school-creation/link?b=1#token=opaque',
      );
      expect(
        linkingTarget(
          Uri.parse('/account_linking/staff/t?b=0&b=1'),
        )!.queryParametersAll['b'],
        ['0', '1'],
      );
      expect(linkingTarget(Uri.parse('/account_linking/staff')), isNull);
    },
  );

  for (final registration in [false, true]) {
    testWidgets('fresh login with public signup set to $registration', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 840);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var outage = true;
      int terms = 0, methods = 0;
      final auth = AuthClient(
        baseUrl: 'http://127.0.0.1:14985',
        client: MockClient((request) async {
          switch (request.url.path) {
            case '/auth/edaya/session':
              return http.Response('{}', 401);
            case '/auth/edaya/methods':
              methods++;
              if (outage) return http.Response('{}', 503);
              return http.Response(
                jsonEncode({
                  'publicAccountRegistration': registration,
                  'methods': [],
                }),
                200,
              );
            case '/auth/edaya/terms':
              terms++;
              if (outage) return http.Response('{}', 503);
              return http.Response('{"enforced":false}', 200);
            default:
              return http.Response('{}', 404);
          }
        }),
      );
      final lifecycle = LevitScopeLifecycleController();
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) {
            configureStaff(
              scope,
              createAuth: () => auth,
              initialLocation: '/login?panel=signup',
            );
            scope.find<SettingsController>().selectLanguage('en');
          },
          child: const StaffApp(),
        ),
      );
      await tester.pumpAndSettle();
      final ctx = tester.element(find.byType(LoginConnectionNotice));
      final controller = ctx.levit.find<StaffLoginController>();
      expect(controller.connectionUnavailable, isTrue);
      expect(controller.signup, isFalse);
      expect(find.text('Unable to reach the sign-in service.'), findsOneWidget);
      final picker = find.text('API settings');
      if (const bool.fromEnvironment('PRODUCTION') ||
          const bool.fromEnvironment('PIN_WEB_API')) {
        expect(picker, findsNothing);
      } else {
        await tester.ensureVisible(picker);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        expect(find.text('API server'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
      outage = false;
      final retry = find.text('Retry loading terms');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(methods, 2);
      expect(terms, 2);
      expect(controller.signup, registration);
      expect(controller.connectionUnavailable, isFalse);
      if (registration) {
        await tester.enterText(find.byType(TextField), 'draft@example.test');
        controller.togglePanel();
        await tester.pumpAndSettle();
        expect(controller.signup, isFalse);
        expect(controller.email.value, 'draft@example.test');
        expect(terms, 2);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
      expect(controller.isClosed, isTrue);
      expect(controller.delivery.isClosed, isTrue);
    });
  }
}
