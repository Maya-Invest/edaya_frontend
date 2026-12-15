import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/app_shell/staff_menu_controller.dart';
import 'package:edaya_staff/app_shell/widgets/navigation.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'staff_test.dart' show Fixture;

Finder link(WorkspaceLink item) => find.byKey(ValueKey(item));
Finder get search => find.descendant(
  of: find.byType(DeskMenuSearch),
  matching: find.byType(TextField),
);

Future<void> withMenu(
  WidgetTester tester,
  Size size,
  Future<void> Function(StaffMenuController, Fixture) check, {
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final lifecycle = LevitScopeLifecycleController();
  final fixture = Fixture();
  await tester.pumpWidget(
    LScope(
      lifecycle: lifecycle,
      configure: (scope) => configureStaff(
        scope,
        createAuth: fixture.auth,
        initialLocation: '/school/students?view=list',
      ),
      child: const StaffApp(),
    ),
  );
  await tester.pumpAndSettle();
  try {
    final menu = tester
        .element(find.byType(Navigation))
        .levit
        .find<StaffMenuController>();
    await check(menu, fixture);
    expect(tester.takeException(), isNull);
  } finally {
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
  testWidgets('one filter and an icon reset preserve the collection view', (
    tester,
  ) async {
    await withMenu(tester, const Size(1280, 900), (menu, fixture) async {
      expect(find.byType(DeskCollectionToolbar),findsOneWidget);
      expect(find.byType(DeskFilterMenu),findsOneWidget);
      expect(find.text('1 fiche'), findsOneWidget);
      expect(find.byTooltip('Actions du tableau'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward),findsNothing);
      expect(find.byIcon(Icons.filter_alt_off_outlined),findsNothing);
      await tester.tap(find.text('Filtrer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photos en attente'));
      await tester.pumpAndSettle();
      expect(menu.shell.route.fields['photoReview'], 'pending');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Filtrer (1)'), findsOneWidget);
      await tester.tap(find.byTooltip('Réinitialiser les filtres'));
      await tester.pumpAndSettle();
      expect(menu.shell.route.fields, {'view': 'list'});
    });
  });

  testWidgets(
    'search reveals authorized links without changing folds or the directory',
    (tester) async {
      await withMenu(tester, const Size(1200, 860), (menu, fixture) async {
        final before = fixture.paths.length;
        expect(link(WorkspaceLink.students), findsOneWidget);
        expect(link(WorkspaceLink.personalInbox), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey(WorkspaceModule.school)));
        await tester.pumpAndSettle();
        expect(link(WorkspaceLink.students), findsNothing);
        expect(link(WorkspaceLink.guardians), findsNothing);
        expect(
          find.descendant(
            of: find.byType(DeskMenuHeading),
            matching: find.text('Élèves'),
          ),
          findsOneWidget,
        );
        await tester.enterText(search, '  ELEVES ecole ');
        await tester.pumpAndSettle();
        expect(link(WorkspaceLink.students), findsOneWidget);
        expect(link(WorkspaceLink.guardians), findsNothing);
        expect(link(WorkspaceLink.personalInbox), findsNothing);
        expect(find.byType(DeskMenuHeading), findsOneWidget);
        await tester.enterText(search, 'Enseignants');
        await tester.pumpAndSettle();
        expect(find.text('Aucun lien trouvé'), findsOneWidget);
        expect(link(WorkspaceLink.teachers), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(menu.hasText, isFalse);
        expect(link(WorkspaceLink.students), findsNothing);
        expect(link(WorkspaceLink.personalInbox), findsOneWidget);
        expect(fixture.paths.length, before);
        await tester.tap(find.byKey(const ValueKey(WorkspaceModule.school)));
        await tester.pumpAndSettle();
        expect(link(WorkspaceLink.guardians), findsOneWidget);
      });
    },
  );

  testWidgets(
    'keyboard search opens the rail drawer without changing the pin',
    (tester) async {
      await withMenu(tester, const Size(768, 900), (menu, fixture) async {
        expect(search, findsNothing);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(menu.focus.hasFocus, isTrue);
        await tester.enterText(search, 'eleves');
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(search, findsNothing);
        expect(menu.shell.pinned, isTrue);
        expect(menu.hasText, isFalse);
        expect(menu.shell.route.uri.path, '/school/students');
      });
    },
  );

  testWidgets('narrow drawer at 200% text clears before dismissal', (
    tester,
  ) async {
    await withMenu(tester, const Size(944, 850), (menu, fixture) async {
      tester.view.physicalSize = const Size(320, 720);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'introuvable');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(search, findsOneWidget);
      expect(menu.hasText, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(search, findsNothing);
    }, scale: 2);
  });
}
