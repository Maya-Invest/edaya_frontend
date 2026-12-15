import 'dart:async';
import 'dart:io';

import 'package:edaya_admin/main.dart';
import 'package:edaya_admin/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_integration_tests/edaya_integration_tests.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

class AdminBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

const adminEmail = 'admin@edaya.test';
const school = 'browser-school';
const readLogs = 'PLATFORM_NOTIFICATION_LOG_READ';
String get api => Platform.environment['EDAYA_API_URL']!;

AuthClient account() {
  final auth = AuthClient(baseUrl: api);
  addTearDown(auth.httpClient.close);
  return auth;
}

Future<AuthResult<AuthUser>> emailProof(AuthClient auth, String email) async {
  final since = DateTime.now();
  expect((await auth.sendEmailOtp(email: email)).isSuccess, isTrue);
  return auth.verifyOtp(await capturedOtp(email, 'email', since));
}

Future<AuthClient> login(String email) async {
  final auth = account();
  final result = await emailProof(auth, email);
  if (auth.registration != null) {
    expect(
      (await auth.completeRegistration(auth.registration!, null)).isSuccess,
      isTrue,
    );
  } else {
    expect(result.error?.code, isNull);
    expect(result.isSuccess, isTrue);
  }
  return auth;
}

HttpTransport transport(AuthClient auth, [String? schoolId]) => HttpTransport(
  baseUrl: api,
  client: auth.businessHttpClient,
  getAccessToken: auth.getAccessToken,
  invalidateAccessToken: auth.invalidateAccessToken,
  getSchoolId: () => schoolId,
  getActorKind: () => schoolId == null ? null : 'staff',
);

PlatformClient platform(AuthClient auth) => PlatformClient(transport(auth));
Json command(Json fields) => {'requestId': uuid(), ...fields};
Json revision(Json row, Json fields) =>
    command({'id': row['id'], 'revision': row['revision'], ...fields});
Matcher status(int value) =>
    isA<ApiError>().having((error) => error.status, 'status', value);

Future<Json> post(HttpTransport api, String path, Json fields) =>
    api.request<Json>(
      'POST',
      '/core/$path',
      options: TransportRequestOptions(body: fields),
    );

Future<AuthClient> claim(String email, DateTime since, String kind) async {
  final token = await capturedOtp(email, 'invitation_email', since);
  final auth = account();
  final review = await auth.verifyInvitation(token);
  expect(review['action'], 'register');
  final result = await auth.completeInvitation(
    command({'claim': review['claim']}),
  );
  expect(result['state'], 'accepted');
  expect(result['kind'], kind);
  return auth;
}

Future<HttpTransport> createSchool(PlatformClient admin, String name) async {
  final email = '${uuid()}@edaya.test';
  final since = DateTime.now();
  final invite = await admin.issueCreationInvitation(
    command({'email': email, 'locale': 'en'}),
  );
  final owner = await claim(email, since, 'school-creation');
  final id = uuid();
  final created = await post(transport(owner), 'onboarding/register-school', {
    'creationInvitationId': invite.id,
    'id': id,
    'name': name,
    'city': 'Abidjan',
    'country': 'CI',
    'financeCurrency': 'XOF',
    'timeZone': 'Africa/Abidjan',
  });
  expect(created['id'], id);
  final scoped = transport(owner, id);
  expect(
    (await post(scoped, 'onboarding/complete-wizard', {}))['wizardCompleted'],
    true,
  );
  return scoped;
}

Future<Json> changeAccess(
  PlatformClient admin,
  String id,
  bool active, {
  String? organization,
}) async {
  final row = (await admin.listSchools(
    {},
  )).items.singleWhere((r) => r.id == id);
  final updated = await admin.updateSchool(
    command({
      'schoolId': id,
      'revision': row.revision,
      'active': active,
      'organizationId': organization,
      'reason': 'Integration access check',
    }),
  );
  expect(updated.policy.active, active);
  return updated;
}

Future<void> until(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (!tester.any(finder) && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsWidgets);
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> press(WidgetTester tester, String label) async {
  await until(tester, find.text(label));
  final button = find.text(label).last;
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

Future<AdminSession> openAdmin(
  WidgetTester tester,
  AuthClient auth,
  String location, {
  double width = 1440,
}) async {
  tester.view.devicePixelRatio = 1;
  // The live binding otherwise lays out at 800 x 600 even when MediaQuery
  // reports a desktop viewport, so sidebar controls can be outside hit testing.
  final size = Size(width, 960);
  tester.view.physicalSize = size;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  late AdminSession session;
  await tester.pumpWidget(
    LScope(
      configure: (scope) {
        session = scope.put(() => AdminSession(auth));
        session.select('locale', 'en');
        unawaited(session.restore());
      },
      child: AdminApp(initialLocation: location),
    ),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
  });
  return session;
}
