import 'dart:convert';
import 'dart:io';

import 'package:edaya_admin/core/scope.dart';
import 'package:edaya_admin/core/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support.dart';

/// A disposable local Worker. See README.md, "Check it against the real API".
final api = Platform.environment['EDAYA_API_URL'] ?? '';
final mailbox = Platform.environment['EDAYA_TEST_OTP_FILE'] ?? '';

String? get skipReason {
  if (api.isEmpty || mailbox.isEmpty) return 'needs a local development API';
  // These tests suspend schools and end sessions. Never on a shared server.
  if (Uri.parse(api).host != '127.0.0.1') return 'runs only against 127.0.0.1';
  return null;
}

const adminEmail = 'admin@edaya.test';

Future<Json> mail(String to, String channel, DateTime since) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    for (final line in File(mailbox).readAsLinesSync().reversed) {
      final Json row = jsonDecode(line) as Json;
      if (row['destination'] == to &&
          row['channel'] == channel &&
          (row['deliveredAt'] as int) >= since.millisecondsSinceEpoch) {
        return row;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError('No $channel message arrived');
}

Future<AuthClient> signIn(String email) async {
  final auth = AuthClient(baseUrl: api);
  final since = DateTime.now();
  final sent = await auth.sendEmailOtp(email: email);
  if (!sent.isSuccess) throw sent.error!;
  final result = await auth.verifyOtp((await mail(email, 'email', since))['code'] as String);
  if (auth.registration case final offer?) {
    final made = await auth.completeRegistration(offer, null);
    if (!made.isSuccess) throw made.error!;
  } else if (!result.isSuccess) {
    throw result.error!;
  }
  return auth;
}

HttpTransport transport(AuthClient auth, [String? school]) => HttpTransport(
  baseUrl: api,
  client: auth.businessHttpClient,
  getAccessToken: auth.getAccessToken,
  invalidateAccessToken: auth.invalidateAccessToken,
  getSchoolId: () => school,
  getActorKind: () => school == null ? null : 'staff',
);

Json command(Json fields) => {'requestId': newRequestId(), ...fields};

/// Schools, people and work in every state the pages show.
class Seeded {
  Seeded({this.grantMinutes = 30});

  final int grantMinutes;
  late final PlatformClient admin;
  late final AuthClient auth;
  late final String school, organization, openCase, consentCase, grant, waitingGrant, integration;
  static const customer = 'customer@edaya.test', reader = 'reader@edaya.test';

  static Future<Json> post(HttpTransport to, String path, Json body) =>
      to.request<Json>('POST', '/core/$path', options: TransportRequestOptions(body: body));

  Future<void> fill() async {
    final tag = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    auth = await signIn(adminEmail);
    admin = PlatformClient(transport(auth));
    await signIn(customer);
    await signIn(reader);
    if (!(await admin.list()).any((row) => row['email'] == reader)) {
      await admin.create(
        command({
          'email': reader,
          'permissions': ['PLATFORM_SUPPORT_READ', 'PLATFORM_SCHOOL_READ'],
        }),
      );
    }
    organization = newRequestId();
    await admin.saveOrganization(
      command({
        'id': organization,
        'revision': 0,
        'organization': {
          'name': 'Réseau $tag',
          'email': 'contact@edaya.test',
          'phone': null,
          'address': null,
          'archived': false,
        },
      }),
    );
    final email = 'owner-$tag@edaya.test';
    final since = DateTime.now();
    final Json invite =
        await admin.issueCreationInvitation(command({'email': email, 'locale': 'fr'})) as Json;
    final token = (await mail(email, 'invitation_email', since))['token'] as String;
    final owner = AuthClient(baseUrl: api);
    final review = await owner.verifyInvitation(token);
    await owner.completeInvitation(command({'claim': review['claim']}));
    school = newRequestId();
    await post(transport(owner), 'onboarding/register-school', {
      'creationInvitationId': invite['id'],
      'id': school,
      'name': 'Lycée $tag',
      'city': 'Abidjan',
      'country': 'CI',
      'financeCurrency': 'XOF',
      'timeZone': 'Africa/Abidjan',
    });
    final scoped = transport(owner, school);
    await post(scoped, 'onboarding/complete-wizard', {});
    await admin.issueCreationInvitation(
      command({'email': 'pending-$tag@edaya.test', 'locale': 'en'}),
    );
    final Json mine =
        await admin.createSupportCase(
              command({
                'schoolId': school,
                'subject': 'Import des élèves $tag',
                'description': 'Le fichier est refusé.',
              }),
            )
            as Json;
    openCase = mine['id'] as String;
    await admin.replySupportCase(
      command({
        'id': openCase,
        'revision': mine['revision'],
        'text': 'Vérifier le format',
        'internal': true,
      }),
    );
    final theirs = await post(
      scoped,
      'school-administration/support/create',
      command({'subject': 'Aide demandée $tag', 'description': 'Accord du propriétaire'}),
    );
    consentCase = theirs['id'] as String;
    Future<Json> ask(String id) async =>
        await admin.requestSupportGrant(
              command({
                'caseId': id,
                'actions': ['school.summary', 'school.structure', 'school.onboarding'],
                'minutes': grantMinutes,
              }),
            )
            as Json;
    final asked = await ask(consentCase);
    grant = asked['id'] as String;
    await post(
      scoped,
      'school-administration/support/decide-access',
      command({'id': grant, 'revision': asked['revision'], 'decision': 'approve'}),
    );
    waitingGrant = (await ask(openCase))['id'] as String;
    final Json made =
        await admin.createIntegration(
              command({
                'schoolId': school,
                'clientId': 'payroll-$tag',
                'accessClass': 'read',
                'actionScopes': ['STUDENT_READ'],
                'expiresAt': null,
              }),
            )
            as Json;
    integration = (made['integration'] as Json? ?? made)['id'] as String;
  }
}

Future<void> idle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    final busy =
        find.byType(LoadingState).evaluate().isNotEmpty ||
        find.byType(LinearProgressIndicator).evaluate().isNotEmpty ||
        find.text('…').evaluate().isNotEmpty;
    if (!busy) return;
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> wait(WidgetTester tester, Finder finder, {bool quiet = true}) async {
  for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
  await settle(tester);
  if (!quiet) await idle(tester);
  if (finder.evaluate().isEmpty) {
    debugPrint('On screen: ${words(tester)}');
    debugPrint('At: ${tester.element(find.byType(Scaffold).first).nav.location}');
  }
  expect(finder, findsWidgets);
}

/// Signs in through the pages, as an operator does.
Future<void> enter(
  WidgetTester tester, {
  String email = adminEmail,
  Size? size,
  http.Client? client,
}) async {
  final since = DateTime.now();
  await openApp(
    tester,
    '/',
    live: AuthClient(baseUrl: api, client: client),
    size: size ?? const Size(1440, 1000),
  );
  await wait(tester, find.text('Send me a code'));
  await tester.enterText(find.byType(TextField).first, email);
  if (find.byType(Checkbox).evaluate().isNotEmpty) await tap(tester, find.byType(Checkbox));
  await tap(tester, find.text('Send me a code'));
  final code = (await tester.runAsync(() => mail(email, 'email', since)))!['code'] as String;
  await wait(tester, find.text('Continue'));
  await tester.enterText(find.byType(TextField).first, code);
  if (find.text('Continue').evaluate().isNotEmpty) await tap(tester, find.text('Continue'));
  for (var i = 0; i < 80 && find.text('Enter your code').evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
  await settle(tester);
  await idle(tester);
  expect(find.text('Enter your code'), findsNothing);
}

String words(WidgetTester tester) => [
  for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? w.textSpan?.toPlainText(),
  for (final w in tester.widgetList<SelectableText>(find.byType(SelectableText))) w.data,
].nonNulls.join(' | ');
