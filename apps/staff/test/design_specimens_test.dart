import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/features/design_specimens/design_specimens_controller.dart';
import 'package:edaya_staff/features/design_specimens/design_specimens_page.dart';
import 'package:edaya_staff/features/design_specimens/sample_collection.dart';
import 'package:edaya_staff/features/design_specimens/sample_tasks.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

class _Fixture {
  final lifecycle = LevitScopeLifecycleController();
  Future<DesignSpecimensController> open(
    WidgetTester tester,
    String url, {
    double width = 1280,
  }) async {
    tester.view.physicalSize = Size(width, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: edayaWebTheme(dark: false),
          home: DesignSpecimensPage(Uri.parse(url)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester
        .element(find.byType(DeskPage))
        .levit
        .find<DesignSpecimensController>();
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

void main() {
  for (final width in [320.0, 1280.0]) {
    testWidgets('all design sections fit at $width and 200% preview', (
      tester,
    ) async {
      final f = _Fixture();
      final c = await f.open(
        tester,
        '/__design?referenceFrame=1&referenceLocale=en&referenceScale=2',
        width: width,
      );
      expect(c.scale, 2);
      expect(c.language, 'en');
      expect(c.framed, isTrue);
      expect(tester.takeException(), isNull);
      for (final preset in [360, 768, 1024, 1280, 0]) {
        c.changeWidth(preset);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'preview width $preset');
      }
      for (final section in DesignSpecimensController.sections) {
        c.changeSection(section);
        await tester.pumpAndSettle();
        expect(c.section, section);
        expect(tester.takeException(), isNull, reason: section);
      }
      c.changeLanguage('fr');
      c.changeAppearance(true);
      c.changeSection('foundations');
      await tester.pumpAndSettle();
      expect(find.text('Titre de page · Poppins'), findsOneWidget);
      await f.close(tester);
      expect(c.isClosed, isTrue);
    });
  }

  testWidgets('inset confirmation simulates failure, then success', (
    tester,
  ) async {
    final f = _Fixture();
    final c = await f.open(
      tester,
      '/__design?referenceLocale=en#confirmations',
    );
    for (final failed in [true, false]) {
      c.simulate(failed);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      if (failed) {
        expect(c.deleted, isNull);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      } else {
        expect(c.deleted, isTrue);
      }
    }
    await f.close(tester);
  });
  testWidgets(
    'collection selection resets on filters and related records can return',
    (tester) async {
      final f = _Fixture();
      await f.open(tester, '/__design?referenceLocale=en#collections');
      final c = tester
          .element(find.byType(DeskSearchField))
          .levit
          .find<SampleCollectionController>();
      c.toggleSelection();
      c.selectAll();
      expect(c.selection, hasLength(3));
      c.filter('issa');
      expect(c.rows, hasLength(1));
      expect(c.selection, isEmpty);
      c.toggleSelection();
      c.inspect(2);
      await tester.pumpAndSettle();
      expect(find.byType(DeskSearchField), findsNWidgets(2));
      final related = tester
          .element(find.byType(DeskSearchField).last)
          .levit
          .find<SampleCollectionController>();
      related.inspect(3);
      expect(c.profile!.id, 3);
      c.back();
      expect(c.profile!.id, 2);
      await f.close(tester);
      expect(c.isClosed, isTrue);
      expect(related.isClosed, isTrue);
    },
  );
  testWidgets(
    'grades validate changes and preserve scored, absent and exempt marks',
    (tester) async {
      final f = _Fixture();
      await f.open(
        tester,
        '/__design?referenceLocale=en&referenceScale=2#tasks',
        width: 320,
      );
      await tester.ensureVisible(find.text('Grades'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grades'));
      await tester.pumpAndSettle();
      final c = tester
          .element(find.byType(CloseButton))
          .levit
          .find<SampleEditorController>();
      expect(c.gradeFields, hasLength(30));
      expect(c.canSave, isFalse);
      c.grade(0, '21');
      expect(c.invalid(0), isTrue);
      c.grade(0, '');
      expect(c.changes, isEmpty);
      c.grade(0, '15,25');
      c.grade(1, '', status: SampleDesignation.absent);
      c.grade(2, '', status: SampleDesignation.exempt);
      expect(c.changes, hasLength(3));
      expect(c.canSave, isTrue);
      c.submit();
      await tester.pumpAndSettle();
      expect(find.text('Recorded'), findsNWidgets(3));
      expect(c.canSave, isFalse);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    },
  );
  testWidgets('attendance needs both marks and task edits are local', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester, '/__design?referenceLocale=en#tasks');
    await tester.tap(find.text('Attendance'));
    await tester.pumpAndSettle();
    final c = tester
        .element(find.byType(CloseButton))
        .levit
        .find<SampleEditorController>();
    c.attend(0, 'late');
    expect(c.canSave, isFalse);
    c.attend(1, 'present');
    expect(c.canSave, isTrue);
    c.submit();
    expect(c.saved, isTrue);
    await f.close(tester);
    expect(c.isClosed, isTrue);
  });
}
