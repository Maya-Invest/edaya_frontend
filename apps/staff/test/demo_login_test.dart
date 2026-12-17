import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/features/demo_login/demo_login_controller.dart';
import 'package:edaya_staff/features/demo_login/demo_login_page.dart';
import 'package:edaya_staff/features/login/login_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();

  test('demo accepts only exact local Rust origins', () {
    expect(supportsDemoLogin('http://127.0.0.1:14985'), isTrue);
    expect(supportsDemoLogin('http://localhost:9999'), isTrue);
    for (final invalid in [
      'https://api-rs.edayaplus.com',
      'https://staging.api-rs.edayaplus.com',
      'http://localhost.example.test',
      'http://localhost@127.0.0.1:14985',
      'http://localhost:9999/path',
      'http://localhost:9999?host=example.test',
      '',
    ]) {
      expect(supportsDemoLogin(invalid), isFalse);
    }
  });

  for (final narrow in [false, true]) {
    testWidgets(
      'demo selection only prefills and switching disposes the login scope, narrow=$narrow',
      (tester) async {
        tester.view.physicalSize = Size(narrow ? 320 : 1179, 860);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        if (narrow) {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        final posts = <String>[];
        final auth = AuthClient(
          baseUrl: 'http://127.0.0.1:14985',
          client: MockClient((request) async {
            final path = request.url.path;
            if (request.method == 'POST') posts.add(path);
            return switch (path) {
              '/auth/edaya/session' => http.Response('{}', 401),
              '/auth/edaya/terms' => http.Response('{"enforced":false}', 200),
              '/auth/edaya/methods' => http.Response('{"methods":[]}', 200),
              _ => http.Response('{}', 404),
            };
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
                initialLocation: demoLoginPath,
              );
              if (narrow) {
                final settings = scope.find<SettingsController>();
                settings.selectLanguage('en');
                settings.setAppearance('dark');
              }
            },
            child: const StaffApp(),
          ),
        );
        await tester.pumpAndSettle();
        final demo = find.byType(DemoLoginPage);
        final context = tester.element(demo);
        final router = context.levit.find<StaffRouter>();
        final identifier = find.byKey(const Key('auth-identifier'));
        expect(find.byType(TextField), findsNothing);
        expect(posts, ['/auth/edaya/session']);
        const accounts = {
          'Aminata Koné': 'a.kone',
          'Jean-Baptiste Aka': 'j.aka',
          'Mme Assi': 'f.assi',
          'Mme Zongo': 'm.zongo',
        };
        for (final entry in accounts.entries) {
          final name = find.text(entry.key);
          final row = find
              .ancestor(of: name, matching: find.byType(InkWell))
              .first;
          expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
          await tester.ensureVisible(name);
          await tester.pumpAndSettle();
          if (entry.key == accounts.keys.first) {
            Focus.of(tester.element(name)).requestFocus();
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          } else {
            await tester.tap(name);
          }
          await tester.pumpAndSettle();
          final form = tester
              .element(identifier)
              .levit
              .find<StaffLoginController>();
          final input = tester.widget<EditableText>(find.byType(EditableText));
          expect(input.readOnly, isFalse);
          expect(input.controller.text, '${entry.value}@ecole-ci.edaya.dev');
          expect(router.location.value.uri.toString(), demoLoginPath);
          await tester.enterText(identifier, '+2250712345678');
          expect(form.email.value, '+2250712345678');
          auth.pendingChallenge = 'old-demo-challenge';
          final change = find.text(
            narrow ? 'Choose another account' : 'Changer de compte',
          );
          await tester.ensureVisible(change);
          await tester.pumpAndSettle();
          await tester.tap(change);
          await tester.pumpAndSettle();
          expect(form.isClosed, isTrue);
          expect(form.delivery.isClosed, isTrue);
          expect(auth.pendingChallenge, isNull);
          expect(find.byType(TextField), findsNothing);
          expect(tester.takeException(), isNull);
        }
        expect(posts, ['/auth/edaya/session']);
        final exit = find.text(
          narrow ? 'Back to sign in' : 'Retour à la connexion',
        );
        await tester.ensureVisible(exit);
        await tester.pumpAndSettle();
        await tester.tap(exit);
        await tester.pumpAndSettle();
        expect(router.location.value.uri.path, '/login');
        expect(demo, findsNothing);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          isEmpty,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await closeScopeLifecycleInTest(
          lifecycle,
          pump: tester.pump,
          runAsync: tester.runAsync,
        );
      },
    );
  }
}
