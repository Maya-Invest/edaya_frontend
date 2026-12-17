import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/features/students/profile/student_profile_page.dart';
import 'package:edaya_staff/router/staff_navigation.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'student_profile_test.dart' show StudentProfileFixture;

void main() {
  final list = Uri.parse('/school/students?view=list');
  final profile = Uri.parse('/school/students/s/profile?view=list');
  final edit = Uri.parse(
    '/school/students/s/profile?modal=edit-profile&view=list',
  );
  test('Every inspection resolves through the production route registry', () {
    const routes = WorkspaceNavigation.routes;
    expect(routes, hasLength(143));
    final ids = <String>{};
    for (final route in routes) {
      final uri = Uri.parse(
        route.pattern.replaceAll(RegExp(r'\[[^\]]+\]'), 'sample'),
      );
      final nav = StaffNavigation(uri);
      expect(nav.id, route.id, reason: route.pattern);
      if (nav.inspecting) ids.add(route.id);
    }
    expect(ids, hasLength(52));
    expect(ids, StaffNavigation.inspections);
    expect(StaffNavigation(edit).dismissesTo(StaffNavigation(profile)), isTrue);
    expect(StaffNavigation(profile).dismissesTo(StaffNavigation(list)), isTrue);
    expect(StaffNavigation(list).secondary, isFalse);
  });

  test(
    'Owned traversal unwinds edits, tabs and links only in the current workspace',
    () {
      final trail = StaffTrail()..scope(Object());
      final root = trail.record(list, replace: true);
      final inspected = trail.record(profile, replace: false, current: root);
      final editor = trail.record(edit, replace: false, current: inspected);
      expect(trail.distance(editor, edit, profile), 1);
      expect(trail.distance(inspected, profile, list), 1);
      final guardian = Uri.parse('/school/guardians/g');
      final linked = trail.record(guardian, replace: false, current: inspected);
      expect(trail.distance(linked, guardian, list), 2);
      expect(trail.distance(editor, edit, profile), isNull);
      expect(trail.distance(null, guardian, list), isNull);
      final dashboard = Uri.parse('/dashboard');
      final main = trail.record(dashboard, replace: false, current: linked);
      final direct = trail.record(profile, replace: false, current: main);
      expect(trail.distance(direct, profile, list), isNull);
      trail.scope(Object());
      expect(trail.distance(linked, guardian, list), isNull);
    },
  );

  testWidgets(
    'Inspection, Cancel and Close preserve the live directory and reverse the scrim',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 960);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final fixture = StudentProfileFixture();
      final directory = await fixture.mount(t);
      try {
        final router = directory.shell.router;
        final source = t.element(find.byType(DirectoryList));
        final barriers = find.byKey(const ValueKey('staff-scrim'));
        double alpha() => t.widget<ModalBarrier>(barriers.last).color!.a;
        router.open(profile);
        await t.pump();
        await t.pump();
        await t.pump(const Duration(milliseconds: 45));
        expect(alpha(), inExclusiveRange(0, .32));
        await t.pumpAndSettle();
        expect(alpha(), closeTo(.32, .001));
        expect(t.getSize(find.byType(StudentProfilePage)).width, 720);
        expect(t.element(find.byType(DirectoryList)), same(source));
        // A second link to the same record redirects in place. Its panel
        // must stay visible even if the router reuses the entire subtree.
        router.open(Uri.parse('/school/students/s?view=list'));
        await t.pumpAndSettle();
        expect(router.address, profile);
        expect(alpha(), closeTo(.32, .001));
        router.open(edit);
        await t.pumpAndSettle();
        expect(find.byType(StaffDialog), findsOneWidget);
        expect(barriers, findsNWidgets(2));
        expect(t.widget<ModalBarrier>(barriers.first).color!.a, 0);
        expect(alpha(), closeTo(.36, .001));
        expect(t.element(find.byType(DirectoryList)), same(source));
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(router.address, profile);
        expect(find.byType(StaffDialog), findsNothing);
        await t.tapAt(t.getTopLeft(barriers.first) + const Offset(10, 20));
        await t.pump();
        await t.pump(const Duration(milliseconds: 60));
        expect(alpha(), inExclusiveRange(0, .32));
        await t.pumpAndSettle();
        expect(router.address, list);
        expect(t.element(find.byType(DirectoryList)), same(source));
        expect(barriers, findsNothing);
      } finally {
        await fixture.close(t);
      }
    },
  );
  testWidgets(
    'Reduced motion retains orientation at both sides of the wide breakpoint',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1023, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final fixture = StudentProfileFixture();
      final directory = await fixture.mount(t);
      try {
        directory.shell.router.open(profile);
        await t.pumpAndSettle();
        final record = t.element(find.byType(StudentProfilePage));
        expect(find.byKey(const ValueKey('staff-scrim')), findsNothing);
        t.view.physicalSize = const Size(1024, 900);
        await t.pump();
        final shade = t.widget<ModalBarrier>(
          find.byKey(const ValueKey('staff-scrim')),
        );
        expect(shade.color!.a, closeTo(.32, .001));
        expect(t.element(find.byType(StudentProfilePage)), same(record));
        expect(t.getSize(find.byType(StudentProfilePage)).width, 512);
        directory.shell.router.open(edit);
        await t.pumpAndSettle();
        final field = find
            .descendant(
              of: find.byType(StaffReveal).last,
              matching: find.byType(TextField),
            )
            .first;
        await t.enterText(field, 'Unsaved');
        final input = t.widget<TextField>(field).controller!;
        for (final width in [390, 767, 768, 1023, 1024, 1440]) {
          t.view.physicalSize = Size(width.toDouble(), 860);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: 'width $width');
          expect(t.widget<TextField>(field).controller, same(input));
          expect(input.text, 'Unsaved');
          expect(directory.shell.router.address, edit);
          expect(find.byType(StaffDialog), findsOneWidget);
        }
      } finally {
        await fixture.close(t);
      }
    },
  );
}
