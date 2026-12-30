import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart' hide LoginPage;
import 'package:edaya_teacher_next/features/login/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../tooling/flutter_integration/scope_cleanup.dart';

class _NoPush extends Fake implements PushNotificationService {}

Widget _login(WidgetTester tester) {
  final auth = AuthClient(
    baseUrl: 'https://school.example',
    client: MockClient(
      (request) async => http.Response(
        jsonEncode(
          request.url.path.endsWith('/terms')
              ? {'enforced': false}
              : {'methods': []},
        ),
        200,
      ),
    ),
  );
  return LScope(
    lifecycle: closedWithTest(tester),
    configure: (scope) {
      scope.put<AuthClient>(() => auth);
      scope.put<PendingInvitationStore>(() => PendingInvitationStore());
      scope.put<AppSettingsController>(() => AppSettingsController());
      scope.put<AppSessionController>(
        () => AppSessionController(
          authClient: auth,
          sessionStorage: AuthSessionStorage(),
          pushNotifications: _NoPush(),
          routerRefresh: EdayaRouterRefresh(),
          validateGrants: (_) => null,
          unauthorizedProfileMessage: () => '',
        ),
      );
    },
    child: Builder(
      builder: (context) {
        final settings = context.levit.find<AppSettingsController>();
        return LWatch(() {
          settings.language.value;
          return MaterialApp(
            locale: settings.locale,
            localeResolutionCallback: settings.resolveLocale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const LoginPage(),
          );
        });
      },
    ),
  );
}

void main() {
  testWidgets('login language follows the selection and survives a restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    LevitFlutter.ensureInitialized();
    await AppSettingsController.preload();
    await tester.pumpWidget(_login(tester));
    await tester.pumpAndSettle();
    const email = 'teacher@example.test';
    await tester.enterText(find.byType(TextField), email);
    final picker = byLanguage;
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.text('FR'), findsOneWidget);
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text(email), findsOneWidget);
    await closeTestScopes(tester);
    await AppSettingsController.preload();
    await tester.pumpWidget(_login(tester));
    await tester.pumpAndSettle();
    expect(find.text('FR'), findsOneWidget);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('login-language-fr')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });
}

final byLanguage = find.byKey(const ValueKey('login-language'));
