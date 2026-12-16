import 'dart:async';
import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/account_profile/account_notifications_controller.dart';
import 'package:edaya_staff/features/account_profile/account_profile_controller.dart';
import 'package:edaya_staff/features/account_profile/account_profile_page.dart';
import 'package:edaya_staff/features/account_profile/account_profile_service.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

class _Session extends StaffSession {
  _Session(super.auth, this.active);
  Workspace? active;
  @override
  Workspace? get work => active;
  @override
  AuthUser? get account => active?.account;
  final _state = LxVar(Admission.ready);
  @override
  LxReadable<Admission> get admission => _state.asReadable;
}

class _Host extends LView<StaffRouter> {
  const _Host(this.work);
  final Workspace work;
  @override
  Widget buildView(BuildContext context, StaffRouter controller) {
    final uri = controller.address;
    return Scaffold(
      body: uri.queryParameters['modal'] == 'account-profile'
          ? AccountProfilePage(work)
          : uri.path == '/account/notifications'
          ? AccountNotificationsPage(work)
          : const Text('Origin'),
    );
  }
}

class _Fixture implements Transport {
  _Fixture({bool manage = false}) {
    final member = Membership({
      'schoolId': 'school',
      'actorId': 'staff',
      'schoolName': 'Test',
    });
    work = Workspace(
      member,
      {
        'school': {'ownerSubjectId': 'linked'},
      },
      null,
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'staff',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: [
          for (final grant in ['WORKSPACE_ACCESS', if (manage) 'STAFF_MANAGE'])
            ActionGrant(
              permission: grant,
              scopes: const [SchoolGrantScope()],
              source: GrantSource.owner,
            ),
        ],
      ),
      SchoolClient(this),
      const AuthUser(id: 'u', email: 'owner@example.test'),
      [member],
    );
  }
  final lifecycle = LevitScopeLifecycleController();
  late final Workspace work;
  late _Session session;
  late StaffRouter router;
  Json profile = {
    'accountKind': 'human',
    'schoolId': 'school',
    'id': 'staff',
    'firstName': 'Ada',
    'lastName': 'Fall',
    'subjectId': 'linked',
    'isActive': true,
    'profileRole': 'directeur',
  };
  final paths = <String>[];
  final writes = <Json>[];
  String? locale;
  String user = 'u';
  String policySchool = 'school';
  bool languageError = false, contactError = false;
  Completer<void>? delay;
  final clientOrigin = 'http://127.0.0.1:14984';
  late final auth = AuthClient(
    baseUrl: clientOrigin,
    client: MockClient((request) async {
      final path = request.url.path;
      paths.add(path);
      http.Response json(Object value, [int status = 200]) => http.Response(
        jsonEncode(value),
        status,
        headers: {'content-type': 'application/json'},
      );
      switch (path) {
        case '/auth/edaya/session':
          return json({
            'session': {'id': 's', 'userId': user},
            'user': {'id': user, 'email': 'owner@example.test'},
          });
        case '/auth/edaya/notification-language':
          if (languageError) {
            return json({'code': 'reauthentication_required'}, 401);
          }
          return json({'locale': locale});
        case '/auth/edaya/notification-language/select':
          locale = jsonDecode(request.body)['locale'];
          return json({'locale': locale});
        case '/core/files/memory/photo':
          expectSync(request.method, 'PUT');
          expectSync(request.headers['Content-Type'], 'image/jpeg');
          expectSync(request.bodyBytes.take(2), [255, 216]);
          return http.Response('', 200);
        default:
          return json({}, 404);
      }
    }),
  );

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    switch (path) {
      case '/core/entities/staff-members/staff':
        return profile as T;
      case '/core/commands/update-notification-contact':
        final data = options!.body as Json;
        writes.add(data);
        await delay?.future;
        if (contactError) throw ApiError(503, null);
        profile = {...profile, ...data};
        return profile as T;
      case '/core/school-administration/capabilities':
        return {
              'active': true,
              'profilePhotoMaxBytes': 1048576,
              'schoolId': policySchool,
            }
            as T;
      case '/core/commands/create-profile-photo-upload':
        final data = options!.body as Json;
        expectSync(data['ownerKind'], 'staff');
        expectSync(data['ownerId'], 'staff');
        return {
              'attachmentId': 'test-photo',
              'storageKey': 'file',
              'uploadUrl': '$clientOrigin/core/files/memory/photo',
            }
            as T;
      case '/core/commands/complete-profile-photo-upload':
        expectSync((options!.body as Json)['status'], 'ready');
        return <String, dynamic>{} as T;
      case '/core/commands/update-staff-member-profile':
        final data = options!.body as Json;
        expectSync(data, {
          'staffId': 'staff',
          'photoUrl': '/core/files/test-photo/content',
        });
        profile = {...profile, 'photoUrl': data['photoUrl']};
        return profile as T;
      default:
        throw StateError(path);
    }
  }

  Future<void> open(WidgetTester tester, String path) async {
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          session =
              scope.put<StaffSession>(() => _Session(auth, work)) as _Session;
          router = scope.put(() => StaffRouter(session, _Host(work), path));
        },
        child: Builder(
          builder: (ctx) => MaterialApp.router(
            theme: edayaWebTheme(dark: false),
            routerConfig: ctx.levit.find<StaffRouter>().router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

const _panel = '/dashboard?modal=account-profile&tag=a&tag=b';
const _notifications = '/account/notifications';
AccountNotificationsController _controller(WidgetTester tester) => tester
    .element(find.text('Message language'))
    .levit
    .find<AccountNotificationsController>();

void main() {
  testWidgets(
    'panel reads own identity without admin read grants, traps focus and preserves filters',
    (tester) async {
      final f = _Fixture();
      await f.open(tester, _panel);
      expect(find.text('Ada Fall'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Leadership'), findsOneWidget);
      expect(find.text('Change photo'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      final c = tester
          .element(find.text('My account'))
          .levit
          .find<AccountProfileController>();
      expect(c.heading.hasFocus, isTrue);
      final tabOrigin = tester.getTopLeft(find.text('Notifications'));
      await tester.tap(find.text('Notifications'));
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['modalTab'], 'notifications');
      expect(find.text('Notifications'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Notifications')), tabOrigin);
      expect(c.heading.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(f.router.address.queryParametersAll, {
        'tag': ['a', 'b'],
      });
      expect(find.text('Origin'), findsOneWidget);
      await f.close(tester);
    },
  );

  testWidgets(
    'dirty guard covers locale alone on a 320px, 200% panel and restores focus',
    (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final f = _Fixture();
      await f.open(tester, '$_panel&modalTab=notifications');
      final c = _controller(tester);
      c.select(NotificationLocale.english);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      f.router.open(Uri.parse('/dashboard'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(c.languageDirty, isTrue);
      f.router.open(Uri.parse('/dashboard'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Discard'),
        ),
      );
      await tester.pumpAndSettle();
      expect(f.router.address.path, '/dashboard');
      expect(f.router.address.queryParameters, isEmpty);
      expect(f.locale, isNull);
      await f.close(tester);
    },
  );

  testWidgets(
    'independent account and school saves, retry, validation and clear',
    (tester) async {
      final f = _Fixture();
      await f.open(tester, _notifications);
      final c = _controller(tester);
      expect(c.languageReady, isTrue);
      expect(c.selection, NotificationLocale.school);
      expect(find.text('owner@example.test'), findsOneWidget);
      c.select(NotificationLocale.french);
      c.changeDefault(false);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('notification-email')),
        'bad',
      );
      await c.saveContact();
      expect(c.invalidEmail, isTrue);
      expect(f.writes, isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('notification-email')),
        ' team@example.test ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('notification-phone')),
        ' +1000000000 ',
      );
      await c.saveLanguage();
      expect(f.locale, 'fr');
      expect(c.contactDirty, isTrue);
      expect(c.languageDirty, isFalse);
      f.contactError = true;
      await c.saveContact();
      expect(c.contactNotice, Notice.failed);
      expect(c.contactDirty, isTrue);
      f.contactError = false;
      f.delay = Completer<void>();
      final first = c.saveContact();
      final second = c.saveContact();
      await tester.pump();
      f.delay!.complete();
      await Future.wait([first, second]);
      expect(f.writes, hasLength(2));
      expect(f.writes.last, {
        'notificationEmail': 'team@example.test',
        'notificationPhone': '+1000000000',
      });
      expect(c.contactDirty, isFalse);
      c.changeDefault(true);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('notification-phone')),
        '',
      );
      await c.saveContact();
      expect(f.writes.last, {
        'notificationEmail': null,
        'notificationPhone': null,
      });
      c.select(NotificationLocale.school);
      await c.saveLanguage();
      expect(f.locale, isNull);
      await f.close(tester);
    },
  );

  testWidgets(
    'linked subject required, cross-school response and stale identity rejected',
    (tester) async {
      final f = _Fixture()..languageError = true;
      f.profile.remove('subjectId');
      await f.open(tester, _notifications);
      final c = _controller(tester);
      expect(c.languageNotice, Notice.expired);
      expect(c.staff!.linked, isFalse);
      expect(find.byType(TextField), findsNothing);
      f.profile['schoolId'] = 'another';
      await c.loadContact();
      expect(c.staff, isNull);
      expect(c.contactNotice, Notice.unavailable);
      f.languageError = false;
      await c.loadLanguage();
      c.select(NotificationLocale.english);
      f.user = 'other';
      await c.saveLanguage();
      expect(c.languageNotice, Notice.expired);
      expect(f.locale, isNull);
      await f.close(tester);
    },
  );

  testWidgets('late contact response cannot publish to a replaced workspace', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester, _notifications);
    final c = _controller(tester);
    await tester.enterText(
      find.byKey(const ValueKey('notification-phone')),
      '123',
    );
    f.delay = Completer<void>();
    final pending = c.saveContact();
    await tester.pump();
    expect(f.writes, hasLength(1));
    f.session.active = null;
    f.delay!.complete();
    await pending;
    expect(c.contactNotice, isNull);
    expect(c.staff!.contact.phone, isNull);
    await f.close(tester);
  });

  testWidgets('return=profile navigates only after the contact is saved', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester, '$_notifications?return=profile');
    final c = _controller(tester);
    await tester.enterText(
      find.byKey(const ValueKey('notification-phone')),
      ' 123 ',
    );
    await c.saveContact();
    await tester.pumpAndSettle();
    expect(f.router.address.queryParameters['modal'], 'account-profile');
    expect(f.router.address.queryParameters['modalTab'], 'profile');
    expect(find.text('Ada Fall'), findsOneWidget);
    await f.close(tester);
  });

  testWidgets(
    'photo checks current school policy before uploading, rotates and publishes only after completion',
    (tester) async {
      final f = _Fixture(manage: true);
      await f.open(tester, _panel);
      final c = tester
          .element(find.text('Change photo'))
          .levit
          .find<AccountIdentityController>();
      f.policySchool = 'other';
      await c.preview(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
      expect(c.notice, PhotoNotice.policy);
      await c.save();
      expect(f.paths.any((p) => p.contains('upload')), isFalse);
      f.policySchool = 'school';
      await c.policy();
      c.rotate();
      expect(c.turns, 1);
      await c.save();
      expect(c.notice, PhotoNotice.saved);
      expect(c.dirty, isFalse);
      expect(
        f.paths,
        containsAllInOrder([
          '/core/commands/create-profile-photo-upload',
          '/core/files/memory/photo',
          '/core/commands/complete-profile-photo-upload',
          '/core/commands/update-staff-member-profile',
        ]),
      );
      await f.close(tester);
    },
  );
}
