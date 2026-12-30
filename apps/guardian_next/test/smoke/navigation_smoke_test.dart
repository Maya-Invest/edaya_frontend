import 'package:edaya_shared/src/features/settings/app_settings_models.dart'
    show ThemePreference;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:edaya_guardian_next/app/child_context.dart';
import 'package:edaya_guardian_next/mock/mock_store.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:edaya_guardian_next/features/home/home_page.dart';
import 'package:edaya_guardian_next/features/scolarite/subject_grades_page.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:edaya_shared/edaya_shared.dart';
import '../integration/support/integration_test_lifecycle.dart';
import '../integration/support/prototype_widget_test_harness.dart';
import '../integration/support/pump_prototype_page.dart';
import '../integration/support/design_review_environment.dart';

void main() {
  testWidgets('[guardian-v2.settings.persist] saves the theme from settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettingsController.preload();
    final h = PrototypeWidgetTestHarness()..bootstrap(authenticated: true);
    await pumpPrototypeRoute(tester, h, location: '/settings');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thème'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();
    expect((await AppSettingsStorage.load()).theme, ThemePreference.dark);
    // The sheet closes and the row says what is chosen.
    expect(find.text('Sombre'), findsOneWidget);
    expect(find.text('Clair'), findsNothing);
    expect(
      h.scope.find<AppSettingsController>().theme.value,
      ThemePreference.dark,
    );
  });
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    ApiBaseUrlConfig.configure(appDefaultUrl: 'http://localhost:19998');
    await ApiBaseUrlConfig.load();
    await AppSettingsController.preload();
    LevitFlutter.ensureInitialized();
    await initializeDateFormatting('fr_FR');
    await initializeDateFormatting('en');
    await loadDesignReviewFonts();
  });
  for (final locale in ['fr', 'en']) {
    for (final dark in [false, true]) {
      for (final size in [
        DesignReviewFormFactor.phone,
        DesignReviewFormFactor.tablet,
      ]) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
            'workspace $locale ${dark ? 'dark' : 'light'} ${size.name} $scale',
            (tester) async {
              final h = PrototypeWidgetTestHarness()
                ..bootstrap(authenticated: true);
              h.locale = Locale(locale);
              h.mode = dark ? ThemeMode.dark : ThemeMode.light;
              h.textScale = scale;
              addTearDown(() async {
                await resetIntegrationTestSurface(tester);
                await resetIntegrationTestViewport(tester);
              });
              await pumpPrototypeRoute(
                tester,
                h,
                location: '/home',
                formFactor: size,
              );
              await tester.pumpAndSettle();
              expect(find.byType(HomePage), findsOneWidget);
              expect(find.byType(ChildContextCard), findsOneWidget);
              expect(tester.takeException(), isNull);
              h.router.go('/scolarite/notes');
              await tester.pumpAndSettle();
              final subject = find.text('Anglais').last;
              await tester.ensureVisible(subject);
              await tester.pumpAndSettle();
              await tester.tap(subject);
              await tester.pumpAndSettle();
              expect(find.byType(SubjectGradesPage), findsOneWidget);
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }
  testWidgets('fee amounts and status fit a narrow phone at double text size', (
    tester,
  ) async {
    final h = PrototypeWidgetTestHarness()
      ..bootstrap(authenticated: true)
      ..textScale = 2;
    await configureDesignReviewViewport(tester, DesignReviewFormFactor.phone);
    const size = Size(320, 844);
    tester.view.physicalSize = size;
    await tester.binding.setSurfaceSize(size);
    h.viewportSize = size;
    await tester.pumpWidget(h.designReviewRoot(child: h.buildApp(tester)));
    h.router.go('/fees');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await resetIntegrationTestSurface(tester);
    await resetIntegrationTestViewport(tester);
  });
  Future<PrototypeWidgetTestHarness> open(
    WidgetTester tester, {
    String location = '/home',
    MockStore? store,
  }) async {
    final h = PrototypeWidgetTestHarness()
      ..bootstrap(authenticated: true, store: store);
    addTearDown(() async {
      await resetIntegrationTestSurface(tester);
      await resetIntegrationTestViewport(tester);
    });
    await pumpPrototypeRoute(tester, h, location: location);
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('every feature opens from Home and comes back to it', (
    tester,
  ) async {
    final h = await open(tester);
    expect(find.byType(BackButton), findsNothing);
    for (final (label, path, title) in [
      ('Résultats', '/scolarite/notes', 'Résultats'),
      ('Messages', '/inbox', 'Messages'),
      ('Présences', '/calendar', 'Agenda'),
      ('Programme', '/scolarite/progress', 'Programme'),
      ('Dossier de l’enfant', '/child', 'Dossier de l’enfant'),
      ('Votre avis', '/inbox/avis', 'Votre avis'),
    ]) {
      final tile = find.descendant(
        of: find.byType(HomePage),
        matching: find.text(label),
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(h.router.state.uri.path, path, reason: label);
      expect(
        find.descendant(
          of: find.byType(MobileFrameTitle),
          matching: find.text(title),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull, reason: path);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(h.router.state.uri.path, '/home');
    }
  });

  testWidgets('a page opened by link goes back to its feature, then Home', (
    tester,
  ) async {
    final h = await open(tester, location: '/session/s1');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(h.router.state.uri.path, '/calendar');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(h.router.state.uri.path, '/home');
  });

  testWidgets('a sheet opened by link closes on the page it belongs to', (
    tester,
  ) async {
    final h = await open(tester);
    h.router.go('/fees/fee/${h.store.feeLines.first.id}');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(h.router.state.uri.path, '/fees');
    expect(find.text('Reste à payer'), findsOneWidget);
  });

  testWidgets('the picker changes the child and returns to the feature', (
    tester,
  ) async {
    final h = await open(tester, location: '/fees');
    final first = h.store.activeStudent;
    final other = h.store.students.firstWhere((child) => child.id != first.id);
    // A child of another school is only offered with its school, in the picker.
    expect(find.byTooltip('Passer à ${other.fullName}'), findsNothing);
    await tester.tap(find.byTooltip('${first.fullName} : changer d’enfant'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fermer'), findsOneWidget);
    await tester.tap(find.text(other.fullName));
    await tester.pumpAndSettle();
    expect(h.store.activeStudentId, other.id);
    expect(h.router.state.uri.path, '/fees');
    expect(find.byTooltip('Fermer'), findsNothing);
  });

  testWidgets('a sibling of the same school is one tap away', (tester) async {
    final h = await open(tester, store: _Siblings());
    await tester.tap(find.byTooltip('Passer à Awa Koné'));
    await tester.pumpAndSettle();
    expect(h.store.activeStudentId, 'awa');
    expect(h.router.state.uri.path, '/home');
    expect(find.text('Awa Koné'), findsWidgets);
    expect(find.byTooltip('Passer à Amina Koné'), findsOneWidget);
  });
}

/// Two children in one school.
class _Siblings extends MockStore {
  static const _awa = MockStudent(
    id: 'awa',
    schoolId: 'school-college',
    firstName: 'Awa',
    lastName: 'Koné',
    classLabel: '4ème A',
  );

  @override
  List<MockStudent> get students => [...super.students, _awa];

  @override
  MockStudent get activeStudent =>
      students.firstWhere((child) => child.id == activeStudentId);
}
