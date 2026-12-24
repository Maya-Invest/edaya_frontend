import 'dart:async';
import 'dart:convert';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/invite/invite_controller.dart';
import 'package:edaya_staff/features/invite/invite_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'staff_test.dart' as staff;

const token = 'synthetic-invitation';
const path = '/invite/staff/$token?b=1';

class Fixture {
  String role = 'staff', action = 'accept';
  int? expiry;
  int verifies = 0, signOuts = 0, restores = 0;
  final completions = <Json>[];
  final tokens = <String>[];
  Completer<void>? hold;
  late final SettingsController settings;
  final requestedLanguages = <String>[];
  final termsDelays = <String, Completer<void>>{};
  bool termsUnavailable = false;
  bool registerTerms = false;
  bool enroll = false;
  bool failTerms = false;
  int failure = 0;
  AuthClient auth() => AuthClient(
    baseUrl: 'http://127.0.0.1:14985',
    client: MockClient((request) async {
      http.Response reply(Object value, [int status = 200]) =>
          http.Response.bytes(
            utf8.encode(jsonEncode(value)),
            status,
            headers: {'content-type': 'application/json'},
          );
      switch (request.url.path) {
        case '/public/invitation-claims/verify':
          verifies++;
          tokens.add(jsonDecode(request.body)['token']);
          await hold?.future;
          return reply({
            'claim': 'synthetic-claim',
            'kind': role,
            'action': action,
            'maskedContact': 'a***@example.test',
            'schoolName': 'École des Orangers',
            'expiresAt':
                expiry ?? DateTime.now().millisecondsSinceEpoch + 60000,
          });
        case '/public/invitation-claims/complete':
          completions.add(jsonDecode(request.body));
          if (failure != 0) {
            return reply({
              'code': failTerms ? 'terms_version_changed' : 'retry',
            }, failure);
          }
          if (enroll && completions.last['authenticatorCode'] == null) {
            return reply({
              'kind': role,
              'state': 'enrollment_required',
              'secret': 'fixture-setup',
            });
          }
          return reply({
            'kind': role,
            'state': 'accepted',
            'schoolId': 'invited',
            if (enroll) 'recoveryCodes': ['fixture-code'],
          });
        case '/auth/edaya/terms':
          final locale = request.url.queryParameters['locale']!;
          requestedLanguages.add(locale);
          await termsDelays[locale]?.future;
          if (termsUnavailable) return reply({}, 503);
          return reply({
            'enforced': registerTerms,
            'document': registerTerms
                ? {
                    'title': 'Terms',
                    'version': 'v1',
                    'locale': request.url.queryParameters['locale'],
                    'documentHash': 'sample',
                    'status': 'published',
                    'sections': [],
                  }
                : null,
          });
        case '/auth/edaya/sign-out':
          signOuts++;
          action = 'sign_in';
          return reply({'success': true});
        case '/auth/edaya/session':
          restores++;
          return reply({'user': null, 'session': null});
        default:
          return reply({}, 404);
      }
    }),
  );

  Future<InviteController> mount({String address = path}) async {
    final scope = LevitTestScope();
    addTearDown(scope.close);
    settings = scope.put(SettingsController.new);
    final session = scope.put(() => StaffSession(auth()));
    final controller = scope.put(
      () => InviteController(
        InviteAddress(Uri.parse(address)),
        session,
        settings,
        (_) {},
      ),
    );
    await Future<void>.delayed(Duration.zero);
    return controller;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all legacy hints are ignored when verifying a valid token', () async {
    for (final query in [
      '',
      '?b=0',
      '?b=1',
      '?b=1&b=0',
      '?b=1&b=1',
      '?b=https://other.test',
    ]) {
      final fixture = Fixture();
      await fixture.mount(address: '/invite/staff/$token$query');
      expect(fixture.tokens, [token]);
    }
  });
  test('invalid paths and missing fragments never send a secret', () async {
    for (final uri in [
      '/invite',
      '/invite/staff/link?b=1',
      '/invite/unknown/$token',
      '/invite/staff/short',
    ]) {
      final fixture = Fixture();
      final controller = await fixture.mount(address: uri);
      expect(controller.address.toString(), isNot(contains(token)));
      expect(controller.canSubmit, isFalse);
      expect(fixture.verifies, 0);
      if (uri != '/invite') expect(controller.error, isNotNull);
    }
  });
  test(
    'school ownership keeps the token fragment without routing hints',
    () async {
      final redirected = linkingTarget(
        Uri.parse(
          '/account_linking/school-ownership/link?b=0&b=1#token=$token',
        ),
      )!;
      expect(
        redirected.toString(),
        '/invite/school-ownership/link#token=$token',
      );
      final fixture = Fixture()..role = 'school-ownership';
      final controller = await fixture.mount(address: redirected.toString());
      expect(controller.role, InviteRole.ownership);
      expect(fixture.tokens, [token]);
      expect(fixture.completions, isEmpty);
    },
  );
  test(
    'mobile handoffs, wrong roles and expired claims cannot be accepted on the web',
    () async {
      for (final role in ['teacher', 'guardian']) {
        final fixture = Fixture()..role = role;
        final c = await fixture.mount(address: '/invite/$role/$token');
        expect(c.handoff, isTrue);
        await c.authorize();
        expect(fixture.completions, isEmpty);
      }
      expect(
        (await (Fixture()..role = 'guardian').mount()).error,
        InviteError.invalid,
      );
      final fixture = Fixture()..expiry = 1;
      final expired = await fixture.mount();
      await expired.authorize();
      expect(expired.error, InviteError.expired);
      expect(fixture.completions, isEmpty);
    },
  );
  test(
    'mismatched account signs out then verifies again before sign-in',
    () async {
      final f = Fixture()..action = 'switch_account';
      final c = await f.mount();
      await c.authorize();
      expect(f.signOuts, 1);
      expect(f.verifies, 2);
      expect(c.action, InviteAction.signIn);
      await c.authorize();
      expect(c.signIn, isTrue);
      expect(f.completions, isEmpty);
    },
  );
  test(
    'a late terms document never replaces the selected language or its consent',
    () async {
      final f = Fixture()
        ..action = 'register'
        ..registerTerms = true
        ..termsDelays['fr'] = Completer<void>();
      final c = await f.mount();
      expect(c.terms.isLoading, isTrue);
      c.confirm(true);
      f.settings.selectLanguage('en');
      await Future<void>.delayed(Duration.zero);
      expect(c.terms.valueOrNull?.document?.locale, 'en');
      c.agree(true);
      expect(c.canSubmit, isTrue);
      f.termsDelays.remove('fr')!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.terms.valueOrNull?.document?.locale, 'en');
      expect(c.canSubmit, isTrue);
      f.termsUnavailable = true;
      f.settings.selectLanguage('fr');
      await Future<void>.delayed(Duration.zero);
      expect(c.agreed, isFalse);
      expect(c.terms, isA<LxError<AuthTerms>>());
      expect(c.canSubmit, isFalse);
      f.termsUnavailable = false;
      await c.loadTerms();
      expect(c.terms.valueOrNull?.document?.locale, 'fr');
      expect(c.canSubmit, isFalse);
      c.agree(true);
      expect(c.canSubmit, isTrue);
      expect(f.requestedLanguages, ['fr', 'en', 'fr', 'fr']);
    },
  );

  test(
    'registration gates versioned terms and keeps the same request through enrollment',
    () async {
      final f = Fixture()
        ..action = 'register'
        ..registerTerms = true
        ..enroll = true;
      final c = await f.mount();
      expect(c.canSubmit, isFalse);
      c.confirm(true);
      expect(c.canSubmit, isFalse);
      c.agree(true);
      expect(c.canSubmit, isTrue);
      f.failTerms = true;
      f.failure = 409;
      await c.authorize();
      await Future<void>.delayed(Duration.zero);
      expect(c.agreed, isFalse);
      expect(c.error, InviteError.termsChanged);
      f.failure = 0;
      c.agree(true);
      await c.authorize();
      expect(c.secret, 'fixture-setup');
      c.enterFactor('123');
      expect(c.canSubmit, isFalse);
      c.enterFactor('123456');
      await c.authorize();
      expect(c.codes, ['fixture-code']);
      expect(c.secret, isNull);
      expect(f.restores, 0);
      expect(f.completions.last['authenticatorCode'], '123456');
      expect(f.completions.last['termsAcceptance'], {
        'accepted': true,
        'version': 'v1',
        'locale': 'fr',
      });
      expect(f.completions.map((m) => m['requestId']).toSet(), hasLength(1));
    },
  );
  test(
    'J02 linking recovers only the invited school in a multi-school session',
    () async {
      final f = staff.Fixture();
      const verify = '/public/invitation-claims/verify';
      const complete = '/public/invitation-claims/complete';
      f.responses[verify] = (_) async => {
        'kind': 'staff',
        'action': 'accept',
        'claim': 'synthetic-claim',
        'maskedContact': 'a***@example.test',
        'schoolName': 'Invited',
        'expiresAt': DateTime.now().millisecondsSinceEpoch + 60000,
      };
      f.responses[complete] = (_) async => {
        'kind': 'staff',
        'state': 'accepted',
        'schoolId': 'one',
      };
      var granted = false;
      f.responses['/core/authorization/profiles'] = (_) async => {
        'profiles': [
          {
            'kind': 'staff',
            'schoolId': 'different',
            'actorId': '0',
            'schoolName': 'Other',
          },
          if (granted)
            {
              'kind': 'staff',
              'schoolId': 'one',
              'actorId': 'a',
              'schoolName': 'Invited',
            },
        ],
      };
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final settings = scope.put(SettingsController.new);
      final session = scope.put(() => StaffSession(f.auth()));
      final destinations = <String>[];
      final url = linkingTarget(
        Uri.parse('/account_linking/staff/link?b=1#token=$token'),
      )!;
      final c = scope.put(
        () => InviteController(
          InviteAddress(url),
          session,
          settings,
          destinations.add,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(f.paths.where((p) => p == verify), hasLength(1));
      expect(f.paths, isNot(contains(complete)));
      await c.authorize();
      expect(c.error, InviteError.workspace);
      expect(destinations, isEmpty);
      expect(session.work, isNull);
      granted = true;
      await c.open();
      expect(session.work?.schoolId, 'one');
      expect(destinations, ['/dashboard']);
      expect(f.paths.where((p) => p == complete), hasLength(1));
    },
  );
  test(
    'admission retry and repeated presses never replay acceptance',
    () async {
      final f = Fixture()..failure = 503;
      final c = await f.mount();
      await Future.wait([c.authorize(), c.authorize()]);
      expect(f.completions, hasLength(1));
      f.failure = 0;
      await c.authorize();
      expect(c.error, InviteError.workspace);
      await c.open();
      await c.authorize();
      expect(f.restores, 2);
      expect(f.completions, hasLength(2));
      expect(f.completions.first, f.completions.last);
    },
  );
  testWidgets(
    'entry and registered contact render once at 320 pixels and 200% scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final f = Fixture()..action = 'register';
      final lifecycle = LevitScopeLifecycleController();
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) => configureStaff(
            scope,
            initialLocation: '/invite',
            createAuth: f.auth,
          ),
          child: const StaffApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InvitePage), findsOneWidget);
      expect(f.verifies, 0);
      final scope = tester.element(find.byType(InvitePage)).levit;
      scope.find<StaffRouter>().open(Uri.parse(path));
      await tester.pumpAndSettle();
      expect(find.textContaining('a***@example.test'), findsOneWidget);
      expect(tester.takeException(), isNull);
      scope.find<StaffRouter>().replace('/invite');
      await tester.pumpAndSettle();
      expect(find.textContaining('a***@example.test'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
    },
  );
}
