@Tags(['integration'])
library;

import 'package:edaya_guardian_next/features/context/child_picker.dart';
import 'package:edaya_guardian_next/features/context/student_context_controller.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_guardian_next/features/waiting/waiting_for_students_page.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_integration_tests/edaya_integration_tests.dart';
import 'package:edaya_guardian_next/di/prototype_module.dart';
import 'package:edaya_guardian_next/design/theme.dart';
import 'package:edaya_guardian_next/features/home/home_page.dart';
import 'package:edaya_guardian_next/features/login/login_page.dart' as guardian;
import 'package:edaya_guardian_next/features/push/noop_push_notification_service.dart';
import 'package:edaya_guardian_next/mock/mock_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'support/design_review_environment.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/integration_test_lifecycle.dart';
import 'support/live_api_test_binding.dart';
import '../../../../packages/edaya_shared/test/support/submit_auth.dart';
import '../../../../packages/edaya_shared/test/support/enter_focused_text.dart';
import '../../../../tooling/flutter_integration/scope_cleanup.dart';

Future<void> until(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().length == 1) return;
  }
  fail('Expected authentication outcome: $finder');
}

Future<void> main() async {
  LiveApiWidgetTestBinding();
  tz.initializeTimeZones();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await loadDesignReviewFonts();
  });
  LevitFlutter.ensureInitialized();
  final skip = await resolveIntegrationSkipReason();
  if (skip != null) {
    testWidgets('guardian auth disabled', (_) async {}, skip: true);
    return;
  }
  final config = IntegrationConfig.fromEnvironment();
  late LevitScope scope;
  Widget app(WidgetTester tester) {
    final auth = AuthClient(baseUrl: config.authUrl);
    return LScope(
      lifecycle: closedWithTest(tester),
      name: 'guardian-auth-${DateTime.now().microsecondsSinceEpoch}',
      configure: (current) {
        scope = current;
        registerPrototypeDependencies(
          current,
          store: MockStore(),
          live: true,
          authClient: auth,
          pushNotifications: NoOpPushNotificationService(),
        );
      },
      child: Builder(
        builder: (context) {
          final bootstrap = context.levit.find<AppBootstrapController>();
          return LWatch(() {
            final ready = bootstrap.isReady.value;
            return MaterialApp.router(
              builder: (_, child) =>
                  ready ? child! : const EdayaStartupScreen(),
              theme: PrototypeTheme.light,
              locale: const Locale('fr'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: context.levit.find<GoRouter>(),
            );
          });
        },
      ),
    );
  }

  Future<void> signIn(
    WidgetTester tester, {
    String? email,
    Type destination = HomePage,
  }) async {
    await until(tester, find.byKey(const Key('auth-identifier')));
    email ??= GuardianPortalProfile.mariamKone.email;
    await enterFocusedText(
      tester,
      find.byKey(const Key('auth-identifier')),
      email,
    );
    final since = DateTime.now();
    await submitAuth(tester);
    await until(tester, find.byKey(const Key('auth-code')));
    final code = await capturedOtp(email, 'email', since);
    await enterFocusedText(tester, find.byKey(const Key('auth-code')), code);
    await submitAuth(tester);
    await until(tester, find.byType(destination));
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiBaseUrlConfig.configure(appDefaultUrl: config.baseUrl);
    await ApiBaseUrlConfig.saveOverride(config.baseUrl);
    await AppSettingsController.preload();
  });
  Future<void> mount(WidgetTester tester) async {
    await configureDesignReviewViewport(tester, DesignReviewFormFactor.phone);
    addTearDown(() async {
      await resetIntegrationTestSurface(tester);
      await resetIntegrationTestViewport(tester);
    });
    await tester.pumpWidget(app(tester));
  }

  testWidgets(
    '[guardian-v2.auth.restore-stale] restores a session and requires reauthentication after revocation',
    (tester) async {
      await mount(tester);
      await signIn(tester);
      final credential = scope.find<AuthClient>().renewalCredential!;
      await resetIntegrationTestSurface(tester);
      await tester.pumpWidget(app(tester));
      await until(tester, find.byType(HomePage));
      final revoked = AuthClient(baseUrl: config.authUrl)
        ..restoreRenewalCredential(credential);
      final result = await revoked.signOut();
      expect(result.isSuccess, isTrue);
      await resetIntegrationTestSurface(tester);
      await tester.pumpWidget(app(tester));
      await until(tester, find.byType(guardian.LoginPage));
      await until(tester, find.byKey(const Key('auth-identifier')));
      expect(scope.find<AppSessionController>().hasSchoolSession, isFalse);
      await signIn(tester);
    },
  );
  testWidgets(
    '[guardian-v2.profiles.select] selects an authorized profile and returns to home',
    (tester) async {
      await mount(tester);
      await signIn(tester);
      final session = scope.find<AppSessionController>();
      expect(session.availableProfiles.value, isNotEmpty);
      final groups = await loadChildChoices(scope.find<AuthClient>(), session);
      final group = groups.firstWhere((group) => group.children.isNotEmpty);
      final child = group.children.first;
      scope.find<GoRouter>().go('/profiles');
      await until(tester, find.byType(ChildPicker));
      final choice = find.descendant(
        of: find.byType(ChildPicker),
        matching: find.text(child.fullName),
      );
      await until(tester, choice);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await until(tester, find.byType(HomePage));
      expect(scope.find<StudentContextController>().activeStudentId, child.id);
      expect(session.grants.value?.actorId, group.profile.actorId);
      expect(session.grants.value?.schoolId, group.profile.schoolId);
    },
  );

  Future<void> redeemInvitation(
    WidgetTester tester,
    String email,
    DateTime since,
  ) async {
    final invite = await capturedInvitationRoute(email, since);
    await mount(tester);
    await until(tester, find.byKey(const Key('auth-identifier')));
    scope.find<GoRouter>().go(invite);
    final confirmContact = find.byKey(const Key('invitation-confirm-contact'));
    await until(tester, confirmContact);
    await tester.ensureVisible(confirmContact);
    await tester.tap(confirmContact);
    await tester.pumpAndSettle();
    await until(tester, find.byKey(const Key('auth-submit')));
    await submitAuth(tester);
  }

  testWidgets(
    '[guardian-v2.invitation.accept] verifies the invited contact and joins a new account with one message',
    (tester) async {
      final owner = await PortalSession.signIn(
        config: config.withSchoolOwnerEmail(),
        actorKind: 'staff',
        academicYearId: config.academicYearId,
      );
      final school = await owner.schoolClient.effectiveGrants();
      final id = fixtureId('invited-guardian');
      final email = '$id@integration.edaya.test';
      await owner.schoolClient.registerGuardian({
        'requestId': fixtureId('register'),
        'id': id,
        'schoolId': school.schoolId,
        'firstName': 'Invited',
        'lastName': 'Guardian',
        'email': email,
        'sendAccountInvitation': false,
      });
      final since = DateTime.now();
      final invitation = await owner.schoolClient.sendAccountInvitation({
        'kind': 'guardian',
        'targetId': id,
        'contactValue': email,
      });
      expect(invitation.containsKey('token'), isFalse);
      await redeemInvitation(tester, email, since);
      await until(tester, find.byType(WaitingForStudentsPage));
      final linked = await owner.schoolClient.guardians.get(id);
      expect(
        linked['subjectId'],
        scope.find<AppSessionController>().user.value!.id,
      );
      expect(scope.find<PendingInvitationStore>().review, isNull);
    },
  );

  testWidgets(
    '[guardian-v2.auth.totp-recovery] enrolls an authenticator, signs in with TOTP, and consumes recovery codes once',
    (tester) async {
      final owner = await PortalSession.signIn(
        config: config.withSchoolOwnerEmail(),
        actorKind: 'staff',
        academicYearId: config.academicYearId,
      );
      final school = await owner.schoolClient.effectiveGrants();
      final id = fixtureId('security-guardian');
      final email = '$id@integration.edaya.test';
      await owner.schoolClient.registerGuardian({
        'requestId': fixtureId('register'),
        'id': id,
        'schoolId': school.schoolId,
        'firstName': 'Security',
        'lastName': 'Guardian',
        'email': email,
        'sendAccountInvitation': false,
      });
      await owner.schoolClient.linkGuardianToStudent({
        'id': fixtureId('link'),
        'guardianId': id,
        'studentId': GuardianPortalProfile.mariamKone.primaryStudentId,
        'relationship': 'parent',
      });
      final since = DateTime.now();
      final invitation = await owner.schoolClient.sendAccountInvitation({
        'kind': 'guardian',
        'targetId': id,
        'contactValue': email,
      });
      expect(invitation.containsKey('token'), isFalse);
      await redeemInvitation(tester, email, since);
      await until(tester, find.byType(HomePage));
      scope.find<GoRouter>().go('/account/profile');
      await until(tester, find.text('Sécurité du compte'));
      await tester.ensureVisible(find.text('Sécurité du compte'));
      await tester.tap(find.text('Sécurité du compte'));
      await until(tester, find.text('Configurer l’application'));
      await tester.ensureVisible(find.text('Configurer l’application'));
      await tester.tap(find.text('Configurer l’application'));
      final secretField = find.byKey(const Key('auth-enrollment-secret'));
      await until(tester, secretField);
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while ((tester.widget<SelectableText>(secretField).data ?? '').isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final secret = tester.widget<SelectableText>(secretField).data!;
      if (secret.isEmpty) fail('Authenticator setup secret was not received');
      final enrollmentCode = authenticatorCode(secret);
      await tester.enterText(
        find.byKey(const Key('auth-code')),
        enrollmentCode,
      );
      await submitAuth(tester);
      await until(tester, find.byKey(const Key('auth-recovery-codes')));
      final codes = tester
          .widget<SelectableText>(find.byKey(const Key('auth-recovery-codes')))
          .data!
          .split('\n');
      expect(codes.length, greaterThan(1));
      await tester.ensureVisible(find.byKey(const Key('auth-submit')));
      await submitAuth(tester);
      await until(tester, find.byType(AccountSecurityPage));
      Navigator.of(tester.element(find.byType(AccountSecurityPage))).pop();

      Future<void> logout() async {
        scope.find<GoRouter>().go('/account');
        await until(tester, find.text('Se déconnecter'));
        await tester.ensureVisible(find.text('Se déconnecter'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Se déconnecter'));
        await until(tester, find.byKey(const Key('auth-identifier')));
      }

      Future<void> primaryProof() async {
        await signIn(tester, email: email, destination: guardian.LoginPage);
        await until(tester, find.byKey(const Key('auth-use-recovery')));
        expect(scope.find<AppSessionController>().isAuthenticated, isFalse);
      }

      await logout();
      await primaryProof();
      // Enrollment consumed this counter. Wait for a fresh real authenticator step.
      final nextStep = DateTime.now().add(const Duration(seconds: 31));
      while (authenticatorCode(secret) == enrollmentCode &&
          DateTime.now().isBefore(nextStep)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.enterText(
        find.byKey(const Key('auth-code')),
        authenticatorCode(secret),
      );
      await submitAuth(tester);
      await until(tester, find.byType(HomePage));
      await logout();
      await primaryProof();
      await tester.tap(find.byKey(const Key('auth-use-recovery')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('auth-code')), codes.first);
      await submitAuth(tester);
      await until(tester, secretField);
      final replacementBy = DateTime.now().add(const Duration(seconds: 15));
      while ((tester.widget<SelectableText>(secretField).data ?? '').isEmpty &&
          DateTime.now().isBefore(replacementBy)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final replacementSecret = tester
          .widget<SelectableText>(secretField)
          .data!;
      if (replacementSecret.isEmpty) {
        fail('Recovery must require replacement authenticator enrollment');
      }
      await tester.enterText(
        find.byKey(const Key('auth-code')),
        authenticatorCode(replacementSecret),
      );
      await submitAuth(tester);
      await until(tester, find.byKey(const Key('auth-recovery-codes')));
      await tester.ensureVisible(find.byKey(const Key('auth-submit')));
      await submitAuth(tester);
      await until(tester, find.byType(HomePage));
      await logout();
      await primaryProof();
      await tester.tap(find.byKey(const Key('auth-use-recovery')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('auth-code')), codes.first);
      await submitAuth(tester);
      final controller = tester
          .element(find.byKey(const Key('auth-code')))
          .levit
          .find<LoginController>();
      final rejectedBy = DateTime.now().add(const Duration(seconds: 15));
      while (controller.errorMessage.value.isEmpty &&
          DateTime.now().isBefore(rejectedBy)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(controller.errorMessage.value, isNotEmpty);
      expect(scope.find<AppSessionController>().isAuthenticated, isFalse);
    },
  );
}
