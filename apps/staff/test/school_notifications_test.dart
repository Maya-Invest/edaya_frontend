import 'package:edaya_staff/common/models/message_text.dart';
import 'dart:async';
import 'dart:convert';

import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/school_notifications/school_event.dart';
import 'package:edaya_staff/features/school_notifications/settings_editor.dart';
import 'package:edaya_staff/features/school_notifications/settings_editor_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'staff_test.dart' show Fixture;

const _list = '/configuration/notifications';
const _load = '/core/queries/get-school-notification-configuration';
const _sample = '/core/queries/get-notification-template-preview';
const _write = '/core/commands/update-school-notification-configuration';
const _methods = '/core/queries/get-school-messaging-methods';
const _stamp = '2026-09-01T09:30:00Z';

class _Screen {
  _Screen(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  final settings = <String, dynamic>{
    'schoolId': 'one',
    'defaultLocale': 'fr',
    'updatedAt': _stamp,
    'invitationSmsEnabled': false,
    for (final event in SchoolEvent.values)
      if (!event.invitation)
        event.name: {
          'enable_email': true,
          'enable_push': false,
          'enable_sms': false,
        },
  };
  final writes = <Json>[];
  late StaffRouter router;
  Completer<void>? slow;
  bool conflict = false;
  Future<void> open(
    String suffix, {
    bool allowed = true,
    bool narrow = false,
  }) async {
    if (allowed) f.extraGrants.add('SCHOOL_LIFECYCLE_MANAGE');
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
    f.responses[_load] = (_) async => {
      'settings': settings,
      'availability': {
        'adapters': [
          {
            'purpose': 'business',
            'channel': 'email',
            'healthy': false,
            'configured': true,
            'recentRejections': 4,
            'reason': 'PROVIDER_REJECTING',
          },
        ],
        'whatsappVariants': [
          {
            'key': 'account_invitation',
            'purpose': 'invitation',
            'locale': 'fr',
            'status': 'pending',
            'audience': 'staff',
          },
        ],
      },
    };
    f.responses[_methods] = (_) async => {
      'business': ['whatsapp'],
      'invitation': ['sms', 'whatsapp'],
    };
    f.responses[_sample] = (request) async {
      final input = jsonDecode(request.body);
      if (input['locale'] == 'fr') await slow?.future;
      return {
        ...input as Json,
        'available': true,
        'content': {
          'title': 'Sample ${input['locale']}',
          'html': '<p>Message <b>important</b></p>',
          'sms': {'segments': 2, 'encoding': 'gsm7'},
          'whatsapp': {
            'parameters': ['École', 'Classe'],
            'status': 'pending',
            'templateName': 'test',
            'language': 'fr',
          },
          'buttons': [
            {'label': 'Voir', 'url': 'https://example.invalid'},
          ],
        },
      };
    };
    f.responses[_write] = (request) async {
      final Json patch = jsonDecode(request.body);
      writes.add(patch);
      if (conflict) return {'schoolId': 'other'};
      return {...settings, ...patch};
    };
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: '$_list$suffix',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  SettingsEditorController get editor => tester
      .element(
        find
            .descendant(
              of: find.byType(SettingsEditor),
              matching: find.byType(FilledButton),
            )
            .first,
      )
      .levit
      .find<SettingsEditorController>();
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
  test(
    'catalog covers all settings with localized variables and distinct preview channels',
    () {
      for (final reason in [
        'CHANNEL_UNAVAILABLE',
        'TEMPLATE_UNAVAILABLE',
        'UNRECOGNIZED',
      ]) {
        expect(
          templateLabel('availabilityReason.$reason', const StaffLabels('en')),
          isNot(contains('_')),
        );
      }
      expect(SchoolEvent.values.map((e) => e.key).toSet(), hasLength(14));
      for (final e in SchoolEvent.values) {
        expect(SchoolEvent.fromKey(e.key), e);
        expect(e.previews, hasLength(e.invitation ? 3 : 5));
        for (final language in ['fr', 'en']) {
          for (final v in e.variables) {
            expect(
              templateLabel('variable.$v', StaffLabels(language)),
              isNot(v),
              reason: v,
            );
          }
        }
      }
      expect(
        SchoolEvent.accountInvitation.enabled({'invitationSmsEnabled': true}),
        ['email', 'sms'],
      );
      expect(
        SchoolEvent.accountInvitation.enabled({
          'invitationSmsEnabled': true,
          'phonePolicy': {
            'invitation': {'allowed': []},
          },
        }),
        ['email'],
      );
    },
  );
  test('provider markup becomes inert styled text', () {
    final runs = sampleRuns(
      '<p>Hello &amp; <b>bonjour</b></p><script>bad</script><a href="https://example.invalid">link</a><img src="no">',
    );
    expect(runs.map((e) => e.text).join(), 'Hello & bonjour\nlink');
    expect(runs.last.link, isTrue);
    expect(runs.where((r) => r.bold).single.text, 'bonjour');
  });
  testWidgets(
    'editor deep link needs lifecycle grant before settings or sample',
    (tester) async {
      final s = _Screen(tester);
      await s.open('/announcement.published?modal=edit', allowed: false);
      expect(s.f.paths, isNot(contains(_load)));
      expect(s.f.paths, isNot(contains(_sample)));
      expect(s.writes, isEmpty);
      await s.close();
    },
  );
  testWidgets(
    'bad key returns to filtered list and scale 200% fits on mobile',
    (tester) async {
      final s = _Screen(tester);
      await s.open('/unknown?modal=edit&channel=email&q=photo', narrow: true);
      expect(s.router.address.path, _list);
      expect(s.router.address.queryParameters, {
        'channel': 'email',
        'q': 'photo',
      });
      expect(find.text('Photo d\'élève approuvée'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(s.f.paths, isNot(contains(_sample)));
      await s.close();
    },
  );
  testWidgets('invitation has no event editor and supports phone rules', (
    tester,
  ) async {
    final s = _Screen(tester);
    await s.open('/account_invitation?modal=edit', narrow: true);
    expect(find.byType(SettingsEditor), findsNothing);
    expect(find.text('Sample fr'), findsOneWidget);
    expect(find.text('Push'), findsNothing);
    expect(tester.takeException(), isNull);
    await s.close();
  });
  testWidgets(
    'phone selection retains legacy SMS and prevents re-enabling an unavailable method',
    (tester) async {
      final s = _Screen(tester);
      await s.open('?modal=phone-policy&keep=1', narrow: true);
      final editor = s.editor;
      expect(editor.available('business', 'sms'), isFalse);
      expect(editor.allowed('business'), ['sms']);
      editor.toggle('business', 'sms', false);
      editor.toggle('business', 'sms', true);
      expect(editor.allowed('business'), isEmpty);
      editor.toggle('invitation', 'sms', true);
      expect(editor.allowed('invitation'), isNot(contains('sms')));
      expect(editor.visibleMethods('invitation'), ['whatsapp']);
      editor.toggle('invitation', 'whatsapp', true);
      editor.change('invitation', 'whatsapp');
      await tester.pumpAndSettle();
      await Future.wait([editor.save(), editor.save()]);
      await tester.pumpAndSettle();
      expect(s.writes.single['expectedUpdatedAt'], _stamp);
      expect(
        s.writes.single['phonePolicy']['invitation']['default'],
        'whatsapp',
      );
      expect(s.router.address.query, 'keep=1');
      expect(tester.takeException(), isNull);
      await s.close();
    },
  );
  testWidgets(
    'switch update preserves its version and rejects another school',
    (tester) async {
      final s = _Screen(tester)..conflict = true;
      await s.open('/announcement.published?modal=edit', narrow: true);
      final editor = s.editor;
      editor.change('sms', true);
      await editor.save();
      await tester.pumpAndSettle();
      expect(editor.error, SettingsFailure.save);
      expect(editor.dirty, isTrue);
      expect(s.writes.single, {
        'schoolId': 'one',
        'expectedUpdatedAt': _stamp,
        'events': {
          'announcement.published': {
            'email': true,
            'phone': true,
            'push': false,
          },
        },
      });
      expect(tester.takeException(), isNull);
      await s.close();
    },
  );
}
