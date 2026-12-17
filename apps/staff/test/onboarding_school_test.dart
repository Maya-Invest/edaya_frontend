import 'package:edaya_staff/features/onboarding/data/onboarding_service.dart';
import 'package:edaya_staff/features/onboarding/school/onboarding_school_controller.dart';
import 'package:edaya_staff/features/onboarding/school/onboarding_school_step.dart';
import 'package:edaya_staff/features/onboarding/school/school_calendar.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

const codes = {'CI', 'FR'};
Finder control(String id) => find.byKey(ValueKey('school-$id'));

class _Wizard {
  final app = LevitScopeLifecycleController();
  SchoolInput? saved;
  int count = 0;
  late OnboardingSchoolController controller;
  Future<void> open(WidgetTester tester, {SchoolInput? initial}) async {
    await tester.pumpWidget(
      LScope(
        lifecycle: app,
        configure: (scope) {
          scope
              .put<SettingsController>(SettingsController.new)
              .selectLanguage('en');
        },
        child: MaterialApp(
          theme: edayaWebTheme(dark: false),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(Desk.group),
              child: OnboardingSchoolStep(
                initial: initial ?? SchoolCalendar.defaults(DateTime(2026, 9)),
                ownerIdentifier: 'owner',
                countryCodes: codes,
                onChanged: (next, owner) {
                  expect(owner, 'owner');
                  saved = next;
                },
                onContinue: () {
                  count++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller = tester
        .element(control('name'))
        .levit
        .find<OnboardingSchoolController>();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      app,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
    expect(controller.isClosed, isTrue);
  }
}

void main() {
  test(
    'school dates accept localized input and ISO paste without a time shift',
    () {
      expect(SchoolCalendar.input('1/9/2026', 'fr'), '2026-09-01');
      expect(SchoolCalendar.input('1/9/2026', 'en'), '2026-01-09');
      expect(
        SchoolCalendar.input('2026-09-01T23:00:00-05:00', 'fr'),
        '2026-09-01',
      );
      expect(SchoolCalendar.displayDate('2026-09-01', 'fr'), '01/09/2026');
      expect(SchoolCalendar.parse('2200-01-01'), isNull);
    },
  );

  test('submitted school drafts must include the expected period count', () {
    final data = SchoolCalendar.defaults(DateTime(2026, 9)).toJson();
    final invalid = SchoolInput.fromJson({...data, 'periods': []});
    expect(
      OnboardingSchoolController.validate(invalid, codes),
      contains('periods'),
    );
  });
  test('September starts the year and preserves traditional breaks', () {
    expect(
      SchoolCalendar.defaults(DateTime(2026, 8, 31)).academicYearLabel,
      '2025-2026',
    );
    final school = SchoolCalendar.defaults(DateTime(2026, 9, 1));
    expect(school.academicYearLabel, '2026-2027');
    expect(school.periods.map((p) => p.end), [
      '2026-12-19',
      '2027-04-03',
      '2027-07-03',
    ]);
    expect(school.periods.map((p) => p.start), [
      '2026-09-01',
      '2027-01-05',
      '2027-04-20',
    ]);
  });

  test('split short years inclusively, respecting leap days', () {
    final periods = SchoolCalendar.template(
      'trimester',
      '2024-02-28',
      '2024-03-01',
    );
    expect(periods.map((p) => p.start), [
      '2024-02-28',
      '2024-02-29',
      '2024-03-01',
    ]);
    expect(periods.every((p) => p.start == p.end), isTrue);
    expect(SchoolCalendar.parse('2023-02-29'), isNull);
    expect(
      SchoolCalendar.template(
        'semester',
        '2024-03-01',
        '2024-03-01',
      ).first.start,
      isEmpty,
    );
  });

  testWidgets(
    'school details, country eligibility, language and valid submit',
    (tester) async {
      final w = _Wizard();
      await w.open(tester);
      final c = w.controller;
      c.submit(codes);
      await tester.pumpAndSettle();
      expect(w.count, 0);
      expect(c.focus('name').hasFocus, isTrue);
      await tester.enterText(control('name'), '  École   du parc');
      expect(c.field('short').text, 'École du parc');
      await tester.enterText(control('short'), 'EDP');
      await tester.enterText(control('name'), ' École du parc nord ');
      await tester.enterText(control('city'), ' Paris ');
      await tester.enterText(control('currency'), 'eur');
      c.chooseCountry('Canada', codes);
      expect(c.draft.country, "Côte d'Ivoire");
      c.chooseCountry('France', codes);
      expect(c.draft.timeZone, 'Europe/Paris');
      expect(c.field('label0').text, 'Term 1');
      c.settings.selectLanguage('fr');
      await tester.pumpAndSettle();
      expect(c.field('label0').text, 'Trimestre 1');
      await tester.ensureVisible(find.text('Semesters'));
      await tester.tap(find.text('Semesters'));
      await tester.pumpAndSettle();
      expect(c.draft.periods.length, 2);
      expect(c.draft.periods.last.start, '2027-02-01');
      await tester.ensureVisible(control('continue'));
      await tester.tap(control('continue'));
      await tester.pumpAndSettle();
      expect(w.count, 1);
      expect(w.saved!.name, 'École du parc nord');
      expect(w.saved!.shortName, 'EDP');
      expect(w.saved!.financeCurrency, 'EUR');
      expect(w.saved!.city, 'Paris');
      expect(w.saved!.periods.last.label, 'Semestre 2');
      await w.close(tester);
    },
  );

  testWidgets('custom periods survive year edits and a saved draft restores', (
    tester,
  ) async {
    final w = _Wizard();
    await w.open(tester);
    await tester.enterText(control('end0'), '2026-12-03');
    await tester.enterText(control('label0'), 'Winter');
    await tester.enterText(control('end'), '2027-');
    await tester.enterText(control('end'), '2027-07-15');
    expect(w.saved!.periods.last.end, '2027-07-15');
    expect(w.saved!.periods.first.end, '2026-12-03');
    await w.close(tester);
    final next = _Wizard();
    await next.open(tester, initial: SchoolInput.fromJson(w.saved!.toJson()));
    expect(next.controller.field('label0').text, 'Winter');
    expect(next.controller.field('end0').text, '2026-12-03');
    await next.close(tester);
  });

  testWidgets(
    'invalid dates, overlap, duplicate and out-of-year periods block progress',
    (tester) async {
      final w = _Wizard();
      await w.open(tester);
      final c = w.controller;
      await tester.enterText(control('start1'), '2026-12-19');
      await tester.enterText(control('label1'), 'Term 1');
      await tester.enterText(control('end2'), '2027-08-01');
      await tester.enterText(control('currency'), 'A12');
      c.submit(codes);
      expect(c.issues(codes), containsPair('label1', SchoolIssue.repeated));
      expect(c.issues(codes), containsPair('start1', SchoolIssue.overlap));
      expect(c.issues(codes), containsPair('end2', SchoolIssue.outside));
      expect(c.issues(codes), containsPair('currency', SchoolIssue.currency));
      await tester.enterText(control('start'), '2027-02-29');
      expect(c.issues(codes), containsPair('start', SchoolIssue.date));
      await tester.enterText(control('start'), '2028-02-29');
      expect(c.issues(codes), containsPair('end', SchoolIssue.reversed));
      expect(w.count, 0);
      await w.close(tester);
    },
  );

  testWidgets('narrow school form scales text and has an inset calendar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final w = _Wizard();
    await w.open(tester);
    expect(tester.takeException(), isNull);
    final calendar = find.byTooltip('Choose date').first;
    await tester.ensureVisible(calendar);
    await tester.tap(calendar);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await w.close(tester);
  });
}
