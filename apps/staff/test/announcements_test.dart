import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/announcements/announcement_action_controller.dart';
import 'package:edaya_staff/features/announcements/announcement_records.dart';
import 'package:edaya_staff/features/announcements/announcements_controller.dart';
import 'package:edaya_staff/features/announcements/announcements_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

class _Page {
  _Page(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  late StaffRouter router;
  final draft = <String, dynamic>{
    'id': 'a',
    'schoolId': 'one',
    'title': 'Break',
    'content': 'Autumn dates',
    'priority': 'urgent',
    'status': 'draft',
    'createdAt': '2026-12-02T09:50:00Z',
  };
  final targets = <Json>[];
  final writes = <Json>[];
  Future<void> open(
    String path, {
    bool manage = true,
    bool narrow = false,
  }) async {
    if (manage) f.extraGrants.add('COMMUNICATION_DRAFT_MANAGE');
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
    f.responses['/core/entities/announcements/list'] = (_) async => [
      draft,
      {
        ...draft,
        'id': 'b',
        'title': 'Meeting',
        'priority': 'normal',
        'status': 'published',
        'content': 'Winter',
        'publishedAt': '2026-12-03T09:50:00Z',
      },
    ];
    f.responses['/core/entities/announcement-targets/list'] = (_) async =>
        targets;
    f.responses['/core/entities/guardians/list'] = (_) async => [
      {'schoolId': 'one', 'id': 'g', 'firstName': 'Marie', 'lastName': 'Gaga'},
      {
        'schoolId': 'wrong',
        'id': 'g2',
        'firstName': 'Marie',
        'lastName': 'Bad',
      },
    ];
    f.responses['/core/commands/add-target'] = (req) async {
      final Json fields = jsonDecode(req.body);
      writes.add(fields);
      targets.add(fields);
      return fields;
    };
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: '$listPath$path',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  AnnouncementsController get page => tester
      .element(
        find
            .descendant(
              of: find.byType(AnnouncementsPage),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<AnnouncementsController>();
  AnnouncementActionController get form => tester
      .element(
        find
            .descendant(
              of: find.byType(AnnouncementForm),
              matching: find.byType(FilledButton),
            )
            .first,
      )
      .levit
      .find<AnnouncementActionController>();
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
    'body and facet filters combine, preserving repeated query values on return',
    (tester) async {
      final s = _Page(tester);
      await s.open('?q=autu&priority=urgent&status=draft&ref=1&ref=2');
      expect(s.page.matched.single['id'], 'a');
      s.page.view('a');
      await tester.pumpAndSettle();
      expect(s.page.selected, 'a');
      s.page.back();
      await tester.pumpAndSettle();
      expect(s.router.address.queryParametersAll['ref'], ['1', '2']);
      s.page.filter(reset: true);
      await tester.pumpAndSettle();
      expect(s.page.matched.first['id'], 'b');
      await s.close();
    },
  );
  testWidgets('direct draft action without grants cannot load recipient data', (
    tester,
  ) async {
    final s = _Page(tester);
    await s.open('/a?modal=add-target', manage: false);
    expect(find.byType(AnnouncementForm), findsNothing);
    expect(s.f.paths, isNot(contains('/core/entities/guardians/list')));
    expect(s.page.history, isFalse);
    await s.close();
  });
  testWidgets('published record never opens edit form', (tester) async {
    final s = _Page(tester);
    await s.open('/b?modal=edit');
    expect(s.page.request, isNull);
    await s.close();
  });
  testWidgets(
    'picking a guardian drops foreign records and sends the selected ID only',
    (tester) async {
      final s = _Page(tester);
      await s.open('/a?modal=add-target');
      final form = s.form;
      await form.changeKind('guardian');
      expect(form.valid, isFalse);
      expect(form.options.single['id'], 'g');
      form.select(form.options.single);
      await form.save();
      await tester.pumpAndSettle();
      expect(s.writes.single['targetId'], 'g');
      expect(s.writes.single['targetKind'], 'guardian');
      expect(s.page.canPublish, isFalse);
      expect(s.page.item!['targets'], hasLength(1));
      await s.close();
    },
  );
  testWidgets('broadcast requires independent sending rights and a target', (
    tester,
  ) async {
    final s = _Page(tester);
    s.targets.add({'id': 't', 'announcementId': 'a', 'targetKind': 'school'});
    await s.open('/a?modal=publish');
    expect(s.form.valid, isFalse);
    await s.form.save();
    expect(s.f.paths, isNot(contains('/core/commands/publish-announcement')));
    await s.close();
  });
  testWidgets(
    'broadcast grant enables publish, no duplicate audience or delete with targets',
    (tester) async {
      final s = _Page(tester);
      s.f.extraGrants.add('COMMUNICATION_SEND_BROADCAST');
      s.targets.add({'id': 't', 'announcementId': 'a', 'targetKind': 'school'});
      await s.open('/a?modal=add-target');
      expect(s.form.valid, isFalse);
      expect(s.page.canPublish, isTrue);
      s.page.open(AnnouncementAction.delete);
      await tester.pumpAndSettle();
      expect(s.form.valid, isFalse);
      await s.close();
    },
  );
  testWidgets('draft and detail use normal scrolling at high text scale', (
    tester,
  ) async {
    final s = _Page(tester);
    await s.open('/a', narrow: true);
    expect(tester.takeException(), isNull);
    s.page.open(AnnouncementAction.edit);
    await tester.pumpAndSettle();
    expect(s.form.valid, isFalse);
    expect(tester.takeException(), isNull);
    await s.close();
  });
}
