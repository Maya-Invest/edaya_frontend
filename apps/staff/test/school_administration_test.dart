import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/school_administration/school_administration_page.dart';
import 'package:edaya_staff/features/school_administration/school_administration_controller.dart';
import 'package:edaya_staff/features/support/support_controller.dart';
import 'package:edaya_staff/features/support/support_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

const _root = '/core/school-administration/';

class _Page {
  _Page(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  late StaffRouter router;
  int? error;
  int supportOffset = 0;
  Future<void> open(
    String path, {
    bool manage = true,
    bool owner = true,
    bool narrow = false,
    bool inherited = false,
  }) async {
    if (!owner) f.grantSource = 'manual';
    if (manage) f.extraGrants.add('ACCESS_CONTROL_MANAGE');
    if (narrow) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
    }
    f.responses['${_root}support/context'] = (_) async => {
      'schoolId': 'one',
      'active': true,
      'isOwner': owner,
    };
    f.responses['${_root}preferences/get'] = (_) async => {
      'revision': 3,
      'preferences': {
        'teacherCodes': null,
        'automaticInvitations': false,
        'notifications': inherited
            ? null
            : {
                'enabled': ['email', 'sms'],
                'preferred': 'sms',
              },
      },
      'effective': {
        'allowedChannels': ['email', if (!inherited) 'sms', 'push'],
        'notifications': inherited
            ? null
            : {
                'enabled': ['email'],
                'preferred': null,
              },
        'profilePhotoMaxBytes': 102400,
        'teacherCodes': true,
        'automaticInvitations': false,
      },
    };
    f.responses['${_root}ownership/list'] = (_) async => {
      'items': [
        for (final status in ['pending', 'revoked'])
          {
            'id': status,
            'revision': 3,
            'email': 'owner@example.test',
            'status': status,
            'delivery': 'sent',
            'schoolId': 'one',
            'expiresAt': '2026-12-29T12:00:00Z',
          },
      ],
    };
    for (final key in ['support/list', 'support/grants']) {
      f.responses['$_root$key'] = (req) async {
        expectSync(req.headers['X-School-Id'], 'one');
        expectSync(jsonDecode(req.body)['offset'], supportOffset);
        return {'items': []};
      };
    }
    for (final key in [
      'preferences/update',
      'ownership/start',
      'ownership/act',
    ]) {
      f.responses['$_root$key'] = (req) async {
        writes.add(jsonDecode(req.body));
        if (error != null) throw ApiError(error!, {});
        return {'schoolId': 'one'};
      };
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: path.startsWith('/')
                ? path
                : '/school/administration$path',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenu() async {
    await tester.tap(find.byType(PopupMenuButton<AccountAction>));
    await tester.pumpAndSettle();
  }

  SchoolAdministrationController get page => tester
      .element(
        find
            .descendant(
              of: find.byType(SchoolAdministrationPage),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<SchoolAdministrationController>();
  AdminEditorController get form => tester
      .element(
        find
            .descendant(
              of: find.byType(AdminEditor),
              matching: find.byType(FilledButton),
            )
            .first,
      )
      .levit
      .find<AdminEditorController>();
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'owner opens a separate page that rechecks access before loading transfers',
    (tester) async {
      final s = _Page(tester);
      await s.open('');
      final gate = Completer<void>();
      try {
        const context = '${_root}support/context';
        final request = s.f.responses[context]!;
        s.f.responses[context] = (r) async {
          await gate.future;
          return request(r);
        };
        expect(s.router.address.path, '/configuration/school-preferences');
        expect(find.text('Administration'), findsNothing);
        expect(find.text('Propriété'), findsNothing);
        expect(s.f.paths, isNot(contains('${_root}ownership/list')));
        await s.openMenu();
        await tester.tap(find.text('Propriété de l’école'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
        expect(s.router.address.path, '/account/school-ownership');
        expect(s.page.ownership, isTrue);
        expect(s.page.data, isNull);
        expect(s.page.permits(AdminAction.transfer, null), isFalse);
        expect(find.text('Modifier les préférences'), findsNothing);
        gate.complete();
        await tester.pumpAndSettle();
        expect(s.page.permits(AdminAction.transfer, null), isTrue);
        s.router.backToCaller();
        await tester.pumpAndSettle();
        expect(s.router.address.path, '/configuration/school-preferences');
        expect(s.page.ownership, isFalse);
        expect(s.page.data!.transfers, isEmpty);
      } finally {
        if (!gate.isCompleted) gate.complete();
        await s.close();
      }
    },
  );

  testWidgets('fresh context overrides an outdated owner grant', (
    tester,
  ) async {
    final s = _Page(tester);
    await s.open('');
    s.f.responses['${_root}support/context'] = (_) async => {
      'schoolId': 'one',
      'isOwner': false,
      'active': true,
    };
    s.router.open(Uri(path: '/account/school-ownership'));
    await tester.pumpAndSettle();
    expect(s.f.paths, isNot(contains('${_root}ownership/list')));
    expect(s.page.permits(AdminAction.transfer, null), isFalse);
    await s.openMenu();
    expect(
      find.widgetWithText(PopupMenuItem<AccountAction>, 'Propriété de l’école'),
      findsNothing,
    );
    await s.close();
  });

  testWidgets('denied route never reads school administration', (tester) async {
    final s = _Page(tester);
    await s.open('', manage: false);
    expect(s.f.paths.where((p) => p.startsWith(_root)), isEmpty);
    await s.close();
  });
  testWidgets(
    'non-owner cannot request transfers or set notification defaults',
    (tester) async {
      final s = _Page(tester);
      await s.open('?tab=ownership', owner: false);
      expect(s.f.paths, isNot(contains('${_root}ownership/list')));
      expect(s.router.address.path, '/account/school-ownership');
      expect(find.text('Accès refusé'), findsOneWidget);
      expect(find.byType(SchoolAdministrationPage), findsNothing);
      await s.openMenu();
      expect(
        find.widgetWithText(
          PopupMenuItem<AccountAction>,
          'Propriété de l’école',
        ),
        findsNothing,
      );
      expect(find.text('Assistance'), findsOneWidget);
      await tester.tapAt(const Offset(1, 1));
      await tester.pumpAndSettle();
      s.router.open(Uri(path: '/configuration/school-preferences'));
      await tester.pumpAndSettle();
      s.page.edit(AdminAction.notifications);
      expect(s.page.editing, isNull);
      s.page.edit(AdminAction.preferences);
      await tester.pumpAndSettle();
      s.form.choose('teacherCodes', 'false');
      await s.form.save();
      await tester.pumpAndSettle();
      expect(s.writes.single['preferences'], {
        'automaticInvitations': false,
        'teacherCodes': false,
      });
      expect(s.writes.single['revision'], 3);
      await s.close();
    },
  );
  testWidgets('first preference keeps inherited locked channels hidden', (
    tester,
  ) async {
    final s = _Page(tester);
    await s.open('', inherited: true);
    s.page.edit(AdminAction.notifications);
    await tester.pumpAndSettle();
    expect(find.textContaining('SMS'), findsNothing);
    final c = s.form;
    c.prefer('sms');
    expect(c.preferred, isNull);
    c.prefer('email');
    await c.save();
    await tester.pumpAndSettle();
    final notifications = s.writes.single['preferences']['notifications'];
    expect(notifications['preferred'], 'email');
    expect(
      notifications['enabled'],
      unorderedEquals(['email', 'sms', 'whatsapp', 'push']),
    );
    await s.close();
  });
  testWidgets(
    'locked channels survive changes, conflicts preserve unsaved selection at 200% text',
    (tester) async {
      final s = _Page(tester);
      await s.open('', narrow: true);
      expect(find.textContaining('SMS'), findsNothing);
      expect(s.page.channelState('sms'), 'locked');
      expect(tester.takeException(), isNull);
      s.page.edit(AdminAction.notifications);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('SMS'), findsNothing);
      final c = s.form;
      c.toggle('sms', false);
      expect(c.enabled('sms'), isTrue);
      c.prefer(null);
      expect(c.valid, isFalse);
      c.prefer('email');
      s.error = 409;
      await c.save();
      await tester.pumpAndSettle();
      expect(c.error, AdminError.conflict);
      expect(c.preferred, 'email');
      expect(c.valid, isFalse);
      expect(s.writes.single['preferences']['notifications'], {
        'enabled': ['email', 'sms'],
        'preferred': 'email',
      });
      await s.close();
    },
  );
  testWidgets(
    'ownership request retry uses original id only for unchanged intent',
    (tester) async {
      final s = _Page(tester);
      await s.open('?tab=ownership');
      final c = s.page;
      expect(c.permits(AdminAction.revoke, c.data!.transfers.last), isFalse);
      c.edit(AdminAction.transfer);
      await tester.pumpAndSettle();
      final f = s.form;
      f.emailChanged('bad');
      expect(f.valid, isFalse);
      f.emailChanged('local@example.test');
      s.error = 503;
      await f.save();
      await f.save();
      f.setRetain(true);
      f.setLocale('en');
      s.error = null;
      await f.save();
      await tester.pumpAndSettle();
      expect(s.writes[0]['requestId'], s.writes[1]['requestId']);
      expect(s.writes[0]['requestId'], isNot(s.writes.last['requestId']));
      expect(s.writes.last['retainOutgoingStaff'], isTrue);
      expect(s.writes.last['locale'], 'en');
      c.edit(AdminAction.resend, c.data!.transfers.first);
      await tester.pumpAndSettle();
      await s.form.save();
      await tester.pumpAndSettle();
      expect(s.writes.last['revision'], 3);
      expect(s.writes.last['action'], 'resend');
      c.edit(AdminAction.revoke, c.data!.transfers.first);
      await tester.pumpAndSettle();
      await s.form.save();
      await tester.pumpAndSettle();
      expect(s.writes.last['action'], 'revoke');
      await s.close();
    },
  );
  testWidgets(
    'school preferences opens from Settings and Support opens from Account',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 960);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final s = _Page(tester);
      await s.open('/school/students');
      expect(find.text('Administration'), findsNothing);
      expect(find.text('Propriété de l’école'), findsNothing);
      final preferences = find.text('Préférences de l’école');
      await tester.ensureVisible(preferences);
      await tester.tap(preferences);
      await tester.pumpAndSettle();
      expect(s.router.address.path, '/configuration/school-preferences');
      expect(find.text('Modifier les canaux'), findsOneWidget);
      await s.openMenu();
      await tester.tap(find.text('Assistance'));
      await tester.pumpAndSettle();
      expect(s.router.address, Uri.parse('/support?schoolId=one'));
      expect(find.byType(SupportPage), findsOneWidget);
      await s.close();
    },
  );

  testWidgets('old support links use the active school and keep pagination', (
    tester,
  ) async {
    final s = _Page(tester);
    s.supportOffset = 25;
    await s.open('?tab=support&offset=25&schoolId=other');
    expect(s.router.address, Uri.parse('/support?schoolId=one&offset=25'));
    final c = tester
        .element(
          find
              .descendant(
                of: find.byType(SupportPage),
                matching: find.byType(FilledButton),
              )
              .first,
        )
        .levit
        .find<SupportController>();
    expect(c.data!.member.school, 'one');
    expect(c.hasPrevious, isTrue);
    expect(s.f.paths, contains('${_root}support/grants'));
    await s.close();
  });
}
