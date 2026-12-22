import 'dart:convert';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/src/features/auth/login_controller.dart';
import 'package:edaya_shared/src/features/auth/login_session.dart';
import 'package:edaya_shared/src/features/auth/social_google.dart';
import 'package:edaya_shared/src/features/auth/social_methods.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';
import '../../../tooling/flutter_integration/levit_fixtures.dart';

class _Session implements LoginSession {
  String? id;
  @override
  Future<String?> completeSignIn(AuthUser user) async {
    id = user.id;
    return null;
  }

  @override
  Future<void> clearForApiUrlChange() async {}
}

class _Google extends GoogleSignInPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  _Google(this.cancel);
  final bool cancel;
  String? nonce;
  @override
  Future<void> init(InitParameters params) async {
    expect(nonce, isNull);
    nonce = params.nonce;
  }

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    if (cancel) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
    }
    return AuthenticationResults(
      user: const GoogleSignInUserData(email: 'test@example.org', id: 'id'),
      authenticationTokens: AuthenticationTokenData(idToken: nonce),
    );
  }
}

// A progress bar keeps animating behind each dialog.
Future<void> step(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('each Google attempt uses its own nonce after cancellation', () async {
    final first = _Google(true);
    expect(await nativeCredential(first, 'web', null, 'first'), isNull);
    expect(first.nonce, 'first');
    for (final nonce in ['second', 'third']) {
      expect(
        await nativeCredential(_Google(false), 'web', 'ios', nonce),
        nonce,
      );
    }
  });

  for (final eligible in [false, true]) {
    testWidgets(
      'Recovery route follows verified contact eligibility = $eligible',
      (tester) async {
        final scope = LevitTestScope();
        final auth = AuthClient(
          baseUrl: 'http://localhost:9999',
          client: MockClient((request) async {
            if (request.url.path.endsWith('/methods')) {
              return http.Response('{"methods":[]}', 200);
            }
            if (request.url.path.endsWith('/terms')) {
              return http.Response('{"enforced":false}', 200);
            }
            return http.Response(
              jsonEncode({
                'state': 'totp_required',
                'challenge': 'factor',
                'recoveryEligible': eligible,
              }),
              200,
            );
          }),
        );
        final controller = scope.put(
          () => LoginController(
            authClient: auth,
            session: _Session(),
            defaultEmail: '',
            onSignInSuccess: () async {},
          ),
        );
        await controller.finishSocial(
          await auth.socialLogin('guardian', 'transaction', register: false),
          null,
        );
        expect(controller.mode.value, LoginMode.verifyTotp);
        controller.useRecovery();
        expect(
          controller.mode.value,
          eligible ? LoginMode.recovery : LoginMode.enterEmail,
        );
        await closeEditorTestScope(tester, scope);
      },
    );
  }

  testWidgets(
    'Cancel, retry, correct contact, resend, select school and explicitly link',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final session = _Session();
      final actions = <String>[];
      final scope = LevitTestScope();
      var attempt = 0;
      var verified = false;
      final auth = AuthClient(
        baseUrl: 'http://localhost:9999',
        client: MockClient((r) async {
          final action = r.url.path
              .split('/edaya/')
              .last
              .replaceFirst('social/', '');
          final data = r.body.isEmpty ? {} : jsonDecode(r.body);
          http.Response ok(Object body) => http.Response(jsonEncode(body), 200);
          actions.add(action);
          switch (action) {
            case 'methods':
              return ok({'methods': []});
            case 'terms':
              return ok({'enforced': false});
            case 'providers':
              return ok({
                'providers': ['google', 'apple'],
              });
            case 'start':
              attempt++;
              return ok({'transaction': 't$attempt', 'nonce': 'n$attempt'});
            case 'cancel':
              expect(data['transaction'], 't1');
              return ok({});
            case 'verify':
              expect(data['code'], 'proof-n2');
              return ok({'state': 'contact_verification_required'});
            case 'contact/start':
              if (data['resend'] == true) {
                expect(data['challenge'], 'correct');
                return ok({'challenge': 'resent'});
              }
              return ok({
                'challenge': data['value'] == 'right@example.org'
                    ? 'correct'
                    : 'wrong',
              });
            case 'contact/verify':
              if (data['code'] == '111111') {
                return http.Response(
                  '{"code":"invalid_code","message":"expired"}',
                  400,
                );
              }
              expect(data['challenge'], 'resent');
              return ok({'state': 'registration_required'});
            case 'registration/complete':
              return ok({
                'user': {'id': 'guardian', 'email': 'right@example.org'},
                'token': 'credential',
              });
            case 'resume':
              return ok({
                'state': 'school_link_required',
                'provider': 'apple',
                'invitations': [
                  for (final id in ['A', 'B'])
                    {'schoolName': id, 'inviteeName': 'Guardian', 'id': id},
                ],
              });
            case 'school':
              expect(data['invitationId'], 'B');
              expect(r.headers['Authorization'], 'Bearer credential');
              verified = true;
              return ok({'state': 'identity_link_required'});
            case 'link':
              expect(verified, isTrue);
              expect(data['confirm'], isTrue);
              return ok({'state': 'linked'});
            default:
              fail(action);
          }
        }),
      );
      final login = scope.put(
        () => LoginController(
          authClient: auth,
          session: session,
          defaultEmail: '',
          onSignInSuccess: () async {},
        ),
      );
      await login.loadTerms(locale: 'en');
      expect(login.termsReady, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SocialMethods(
              application: 'guardian',
              auth: auth,
              login: login,
              requestCredential: (provider, nonce) async =>
                  provider == 'google' ? null : 'proof-$nonce',
            ),
          ),
        ),
      );
      await step(tester);
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await step(tester);
      }

      Future<void> enter(String value) async {
        await tester.enterText(find.byType(TextField), value);
        await tap('Continue');
      }

      await tap('Continue with Google');
      expect(actions.last, 'cancel');
      await tap('Continue with Apple');
      await enter('typo@example.org');
      await tap('Change phone or email');
      await enter('right@example.org');
      await enter('111111');
      expect(find.textContaining('Incorrect or expired'), findsOneWidget);
      await tap('Resend code');
      await enter('222222');
      await tap('Continue');
      expect(actions, isNot(contains('link')));
      await tap('B · Guardian');
      expect(actions.last, 'school');
      expect(find.text('Link Apple to your account?'), findsOneWidget);
      await tap('Continue');
      expect(actions.last, 'link');
      expect(session.id, 'guardian');
      await tester.pumpWidget(const SizedBox.shrink());
      await closeEditorTestScope(tester, scope);
    },
  );

  testWidgets(
    'Profile resumes the original school and can decline the identity link',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'edaya_social_guardian_http://localhost:9999': 'saved',
      });
      final actions = <String>[];
      final auth = AuthClient(
        baseUrl: 'http://localhost:9999',
        client: MockClient((r) async {
          final path = r.url.pathSegments.last;
          actions.add(path);
          if (path == 'school') {
            expect(jsonDecode(r.body)['invitationId'], 'school-b');
          }
          return http.Response(
            jsonEncode(switch (path) {
              'providers' => {
                'providers': ['google'],
              },
              'session' => {
                'account': {'identifiers': []},
              },
              'resume' => {
                'provider': 'google',
                'state': 'school_link_required',
                'selected': 'school-b',
              },
              _ => {},
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SocialMethods(application: 'guardian', auth: auth),
          ),
        ),
      );
      await step(tester);
      expect(actions.last, 'school');
      await tester.tap(find.text('Cancel'));
      await step(tester);
      expect(actions.last, 'cancel');
      expect(actions, isNot(contains('link')));
    },
  );
}
