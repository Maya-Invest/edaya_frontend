@Tags(['integration'])
library;

import 'package:edaya_guardian_next/app/child_context.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:edaya_guardian_next/design/components/components.dart';
import 'package:edaya_guardian_next/features/fees/fee_widgets.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_guardian_next/features/calendar/session_detail_page.dart';
import 'package:edaya_guardian_next/features/home/home_page.dart';
import 'package:edaya_guardian_next/features/fees/payment_detail_page.dart';
import 'package:edaya_guardian_next/features/home/dashboard_controller.dart';
import 'package:edaya_guardian_next/features/home/today_panel.dart';
import 'package:edaya_guardian_next/features/context/academic_year_controller.dart';
import 'package:edaya_guardian_next/features/context/student_context_controller.dart';
import 'package:edaya_guardian_next/features/scolarite/results_page.dart';
import 'package:edaya_guardian_next/features/scolarite/subject_grades_page.dart';
import 'package:edaya_guardian_next/features/context/child_picker.dart';
import 'package:edaya_integration_tests/edaya_integration_tests.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'support/guardian_widget_test_harness.dart';
import 'support/live_api_test_binding.dart';
import 'support/pump_guardian_page.dart';
import 'support/pump_until_found.dart';
import 'support/design_review_environment.dart';

Future<void> main() async {
  LiveApiWidgetTestBinding();
  LevitFlutter.ensureInitialized();
  tz.initializeTimeZones();
  final skip = await resolveIntegrationSkipReason();
  if (skip != null) {
    testWidgets('guardian v2 integrations disabled', (_) async {}, skip: true);
    return;
  }
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await loadDesignReviewFonts();
  });

  testWidgets(
    '[guardian-v2.workspace.home] home has the child, today and every feature',
    (tester) async {
      final h = await GuardianWidgetTestHarness.create();
      await pumpGuardianShellUntil<HomePage>(tester, h, initialRoute: '/home');
      final dashboard = tester
          .element(
            find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == '_Dashboard',
            ),
          )
          .levit
          .find<DashboardController>();
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (dashboard.sessions.value == null &&
          dashboard.errors.value.isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(
        dashboard.sessions.value,
        isNotNull,
        reason: 'Home must finish its initial timetable read',
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byWidgetPredicate(
          (widget) => widget is LinearProgressIndicator && widget.value == null,
        ),
        findsNothing,
        reason: 'Loaded sessions must replace the visible loading indicator',
      );
      // Later periods are still empty: the published one stays in view.
      await pumpUntilFound(tester, find.text('Bulletin publié'));
      expect(find.text('Moyenne · Trimestre 1'), findsOneWidget);
      expect(find.byType(ChildContextCard), findsOneWidget);
      expect(find.byType(TodayPanel), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Dossier de l’enfant'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Dossier de l’enfant'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '[guardian-v2.workspace.menu] opens a saved session, fee, receipt and campaign from the menu',
    (tester) async {
      final h = await GuardianWidgetTestHarness.create();
      final profile = h.profile!;
      final owner = await PortalSession.signIn(
        config: IntegrationConfig.fromEnvironment().withSchoolOwnerEmail(),
        actorKind: 'staff',
        academicYearId: profile.academicYearId,
      );
      final feedback = await createFeedbackFixture(
        owner,
        teacherId: 'ci-t1',
        classGroupId: profile.primaryClassGroupId,
        academicYearId: profile.academicYearId,
      );
      final campaignId = feedback['id'] as String;
      addTearDown(() => disposeFeedbackFixture(owner, campaignId));
      await pumpGuardianShellUntil<HomePage>(tester, h, initialRoute: '/home');
      for (final d in const [
        (path: '/calendar', label: 'Présences'),
        (path: '/fees', label: 'Frais'),
        (path: '/inbox/avis', label: 'Votre avis'),
      ]) {
        final menuLabel = find
            .descendant(
              of: find.byType(HomePage),
              matching: find.textContaining(d.label),
            )
            .first;
        await tester.ensureVisible(menuLabel);
        await pumpUntilFound(tester, menuLabel.hitTestable());
        await tester.tap(menuLabel.hitTestable());
        await tester.pump(const Duration(seconds: 1));
        await pumpUntilFound(tester, find.byType(BackButton));
        final loadedContent = switch (d.path) {
          '/calendar' => find.text('Tous les cours'),
          '/fees' => find.text('Reste à payer'),
          '/inbox/avis' => await campaignRow(tester, h, campaignId),
          _ => throw StateError('Missing content check for ${d.path}'),
        };
        await pumpUntilFound(tester, loadedContent);
        expect(find.byType(RouteErrorPage), findsNothing, reason: d.path);
        expect(tester.takeException(), isNull, reason: d.path);
        if (d.path == '/calendar') {
          final date =
              IntegrationConfig.fromEnvironment().calendarReferenceDate;
          final timetable = await h.portalSession!.schoolClient
              .getStudentTimetable({
                'studentId': h.profile!.primaryStudentId,
                'startDate': date,
                'endDate': date,
              });
          final event = (timetable['events'] as List).first as Map;
          h.router.push(
            '/session/${Uri.encodeComponent(event['id'] as String)}',
          );
          final detailPage = find.byType(SessionDetailPage);
          await pumpUntilFound(
            tester,
            find.descendant(
              of: detailPage,
              matching: find.text(
                event['subjectLabel'] as String? ?? event['title'] as String,
              ),
            ),
          );
          expect(
            find.descendant(of: detailPage, matching: find.byType(MobilePage)),
            findsOneWidget,
          );
          h.router.pop();
          await tester.pump(const Duration(milliseconds: 400));
        }
        if (d.path == '/fees') {
          final client = h.portalSession!.schoolClient;
          final query = {
            'studentId': h.profile!.primaryStudentId,
            'academicYearId': h.profile!.academicYearId,
          };
          final charges = await client.studentCharges.listAll(query);
          final charge = charges.firstWhere((r) => r['label'] == 'Scolarité A');
          h.router.push('/fees/fee/${charge['id']}');
          await pumpUntilFound(tester, find.text('Scolarité A'));
          expect(find.byTooltip('Fermer'), findsOneWidget);
          h.router.pop();
          await tester.pump(const Duration(milliseconds: 400));
          final summary = await client.getStudentFinanceSummary(query);
          final history = await client.getPaymentSettlementHistory({
            'accountId': summary['accountId'],
          });
          final receipt = (history['payments'] as List).cast<Map>().firstWhere(
            (r) => r['kind'] == 'receipt',
          );
          final allocatedChargeIds = (history['allocations'] as List)
              .cast<Map>()
              .where(
                (a) =>
                    a['causedByPaymentId'] == receipt['id'] &&
                    a['kind'] != 'reverse',
              )
              .map((a) => a['chargeId'])
              .toSet();
          final expectedFees = charges
              .where((c) => allocatedChargeIds.contains(c['id']))
              .map((c) => c['label'] as String)
              .toSet();
          expect(expectedFees, isNotEmpty);
          h.router.push('/fees/payment/${receipt['id']}');
          final feeMetric = find.byWidgetPredicate(
            (widget) => widget is FeeFact && widget.label == 'Pour',
          );
          await pumpUntilFound(tester, feeMetric);
          expect(
            tester.widget<FeeFact>(feeMetric).value.split(', '),
            unorderedEquals(expectedFees),
          );
          expect(
            find.descendant(
              of: find.byType(PaymentDetailPage),
              matching: find.text(
                lookupAppLocalizations(h.appLocale).paymentKindReceipt,
              ),
            ),
            findsOneWidget,
          );
          h.router.pop();
          await tester.pump(const Duration(milliseconds: 400));
        }
        h.router.go('/home');
        await pumpUntilFound(tester, find.byType(HomePage));
      }
    },
  );
  testWidgets(
    '[guardian-v2.workspace.children] picker selects an authorized sibling',
    (tester) async {
      final h = await GuardianWidgetTestHarness.create();
      await pumpGuardianShellUntil<HomePage>(tester, h, initialRoute: '/home');
      await h.scope.find<AppSessionController>().refreshGrants();
      h.router.push('/children');
      await pumpUntilFound(tester, find.byType(ChildPicker));
      final sibling = h.context!.linkedStudents.firstWhere(
        (r) => r['id'] != h.profile!.primaryStudentId,
      );
      final name = '${sibling['firstName']} ${sibling['lastName']}';
      await pumpUntilFound(tester, find.text(name));
      await tester.tap(find.text(name));
      await tester.pump();
      if (tester.any(find.text('Appliquer'))) {
        await tester.tap(find.text('Appliquer'));
      }
      await pumpUntilFound(tester, find.byType(HomePage));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        h.scope.find<StudentContextController>().activeStudentId,
        sibling['id'],
      );
      expect(find.byTooltip('Fermer'), findsNothing);
    },
  );
  testWidgets(
    '[guardian-v2.results.drilldown] published modules open subject marks',
    (tester) async {
      final h = await GuardianWidgetTestHarness.create();
      final client = h.portalSession!.schoolClient;
      final reports = await client.results.listAll({
        'studentId': h.profile!.primaryStudentId,
        'status': 'published',
      });
      expect(reports, isNotEmpty);
      final period = reports.first['periodId'] as String;
      final data = await client.runQuery('get-guardian-period-results', {
        'studentId': h.profile!.primaryStudentId,
        'periodId': period,
      });
      expect(data['state'], 'published');
      await pumpGuardianShellUntil<ResultsPage>(
        tester,
        h,
        initialRoute: '/scolarite/notes?period=$period',
      );
      await pumpUntilFound(tester, find.text('Bulletin publié'));
      final sections = (data['sections'] as List).cast<Map>();
      expect(sections, isNotEmpty);
      final module = sections.first;
      final subject = module['sectionKind'] == 'module'
          ? (module['subResults'] as List).first as Map
          : module;
      await tester.ensureVisible(find.text(subject['name'] as String).first);
      await tester.tap(find.text(subject['name'] as String).first);
      await pumpUntilFound(tester, find.byType(SubjectGradesPage));
      await pumpUntilFound(
        tester,
        find.textContaining(RegExp(r'^\d+ notes?$|^Aucune note')),
      );
      final marks = (data['marks'] as List)
          .cast<Map>()
          .where(
            (m) =>
                m['subjectId'] == subject['subjectId'] ||
                m['classSubjectId'] == subject['classSubjectId'],
          )
          .toList();
      if (marks.isNotEmpty) {
        final mark = marks.first;
        final detail = await client.getGuardianAssessmentResult({
          'studentId': h.profile!.primaryStudentId,
          'assessmentId': mark['assessmentId'],
        });
        for (final field in [
          'score',
          'designation',
          'grading',
          'originalEntry',
          'rank',
          'participantCount',
        ]) {
          expect(detail['mark'][field], mark[field], reason: field);
        }
        final title = find.text(mark['title'] as String).first;
        await tester.scrollUntilVisible(
          title,
          250,
          scrollable: find.byType(Scrollable).last,
        );
        expect(title, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '[guardian-v2.results.archive] legacy year links select the enrollment context used by Home',
    (tester) async {
      final h = await GuardianWidgetTestHarness.create();
      await pumpGuardianShellUntil<HomePage>(tester, h, initialRoute: '/home');
      final year = h.scope.find<AcademicYearController>().selectedYearId.value;
      final placements = await h.portalSession!.schoolClient.enrollments.list({
        'studentId': h.profile!.primaryStudentId,
      });
      final enrolled = placements.map((row) => row['academicYearId']).toSet();
      final alternate = h.scope
          .find<AcademicYearController>()
          .years
          .value
          .where((r) => r['id'] != year && enrolled.contains(r['id']))
          .firstOrNull;
      h.router.push('/scolarite/notes?year=${alternate?['id'] ?? year}');
      await tester.pump(const Duration(seconds: 1));
      expect(
        h.scope.find<AcademicYearController>().selectedYearId.value,
        alternate?['id'] ?? year,
      );
      h.router.go('/home');
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        h.scope.find<AcademicYearController>().selectedYearId.value,
        alternate?['id'] ?? year,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Future<Finder> campaignRow(
  WidgetTester tester,
  GuardianWidgetTestHarness harness,
  String campaignId,
) async {
  final studentId = harness.scope
      .find<StudentContextController>()
      .verifiedSelection!
      .studentId;
  final campaigns = await listGuardianFamilyFeedbackCampaigns(
    harness.portalSession!.schoolClient,
    studentId: studentId,
  );
  final campaign = campaigns.singleWhere(
    (row) =>
        row.targets.any((t) => t.studentId == studentId) &&
        row.campaignId == campaignId,
  );
  expect(campaign.hasOpenTargets, true);
  final title = campaign.title;
  return find.byWidgetPredicate(
    (widget) =>
        widget is MobileRow &&
        widget.title == title &&
        widget.subtitle ==
            '${campaign.completed} sur ${campaign.total} complétés',
  );
}
