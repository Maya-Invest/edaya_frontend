import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_flutter.dart';

class _Push extends Fake implements PushNotificationService {}

void main() {
  for (final locale in ['en', 'fr']) {
    testWidgets('link invitation review at 200% in $locale', (tester) async {
      LevitFlutter.ensureInitialized();
      var completions = 0;
      var verifications = 0;
      var otpStarts = 0;
      const validToken = 'valid-guardian-invitation-token-1234567890';
      const wrongRoleToken = 'teacher-invitation-token-1234567890';
      const mismatchToken = 'mismatch-invitation-token-1234567890';
      final auth = AuthClient(
        baseUrl: 'https://api.example.test',
        client: MockClient((request) async {
          Object payload = {};
          var status = 200;
          switch (request.url.path) {
            case '/auth/edaya/terms':
              payload = {
                'enforced': true,
                'document': {
                  'version': 'v1',
                  'locale': request.url.queryParameters['locale'] ?? locale,
                  'documentHash': 'fixture',
                  'status': 'published',
                  'title': 'EDaya',
                  'sections': [],
                },
              };
            case '/auth/edaya/methods':
              payload = {'methods': []};
            case '/public/invitation-claims/verify':
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              verifications++;
              final token = body['token'];
              if (token == wrongRoleToken) {
                payload = {
                  'kind': 'teacher',
                  'schoolName': 'École du Lac',
                  'maskedContact': 't•••@example.test',
                  'action': 'register',
                  'claim': 'claim-$verifications',
                  'expiresAt': DateTime.now().millisecondsSinceEpoch + 900000,
                };
              } else if (token == mismatchToken) {
                payload = {
                  'kind': 'guardian',
                  'schoolName': 'École du Lac',
                  'maskedContact': 'p•••@example.test',
                  'currentAccountMaskedContact': 'o•••@example.test',
                  'action': 'switch_account',
                  'claim': 'claim-$verifications',
                  'expiresAt': DateTime.now().millisecondsSinceEpoch + 900000,
                };
              } else if (token == validToken) {
                payload = {
                  'kind': 'guardian',
                  'schoolName': 'École du Lac',
                  'maskedContact': 'p•••@example.test',
                  'action': 'register',
                  'claim': 'claim-$verifications',
                  'expiresAt': DateTime.now().millisecondsSinceEpoch + 900000,
                };
              } else {
                status = 400;
                payload = {'code': 'invalid_invitation'};
              }
            case '/public/invitation-claims/complete':
              completions++;
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['termsAcceptance'], {
                'accepted': true,
                'version': 'v1',
                'locale': locale,
              });
              if (completions == 1) {
                status = 503;
                break;
              }
              payload = {
                'kind': 'guardian',
                'schoolId': 'school',
                'state': 'accepted',
              };
            case '/auth/edaya/otp/start':
              otpStarts++;
            default:
              status = 503;
          }
          return http.Response(
            jsonEncode(payload),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final pending = PendingInvitationStore();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Widget buildApp(String token) => LScope(
        configure: (scope) {
          scope.put<AuthClient>(() => auth);
          scope.put<PendingInvitationStore>(() => pending);
          scope.put<AppSessionController>(
            () => AppSessionController(
              authClient: auth,
              sessionStorage: AuthSessionStorage(),
              pushNotifications: _Push(),
              routerRefresh: EdayaRouterRefresh(),
              validateGrants: (_) => null,
              unauthorizedProfileMessage: () => '',
            ),
          );
        },
        child: MaterialApp(
          locale: Locale(locale),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: InvitationPage(
            token: token,
            routePath: '/invite/guardian/$token',
            onAccepted: () async {},
            onContinueToLogin: () async {},
          ),
        ),
      );

      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      // 1. Wrong role token blocks acceptance in Guardian app.
      await tester.pumpWidget(buildApp(wrongRoleToken));
      await tester.pumpAndSettle();
      expect(find.textContaining('EDaya Prof'), findsWidgets);
      expect(find.byKey(const Key('auth-submit')), findsNothing);

      // 2. Account mismatch warns that current session will be closed.
      await pending.clear();
      await tester.pumpWidget(buildApp(mismatchToken));
      await tester.pumpAndSettle();
      expect(find.textContaining('o•••@example.test'), findsOneWidget);
      expect(find.byKey(const Key('auth-submit')), findsOneWidget);

      // 3. Valid new-account token requires contact confirmation + terms, 0 OTPs.
      await pending.clear();
      await tester.pumpWidget(buildApp(validToken));
      await tester.pumpAndSettle();
      final accept = find.byKey(const Key('auth-submit'));
      expect(find.text('p•••@example.test'), findsOneWidget);
      expect(tester.getSize(accept).height, greaterThanOrEqualTo(48));
      final confirmContact = find.byKey(
        const Key('invitation-confirm-contact'),
      );
      final consent = find.byKey(const Key('auth-terms-accept'));
      expect(tester.widget<CheckboxListTile>(confirmContact).value, isFalse);
      expect(tester.widget<CheckboxListTile>(consent).value, isFalse);
      expect(tester.widget<FilledButton>(accept).onPressed, isNull);
      await tap(confirmContact);
      expect(tester.widget<FilledButton>(accept).onPressed, isNull);
      await tap(consent);
      expect(tester.widget<FilledButton>(accept).onPressed, isNotNull);
      await tap(accept);
      expect(completions, 1);
      expect(tester.widget<CheckboxListTile>(consent).value, isTrue);
      await tap(accept);
      expect(completions, 2);
      expect(pending.review, isNull);
      expect(otpStarts, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
