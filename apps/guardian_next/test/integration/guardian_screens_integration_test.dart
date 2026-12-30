@Tags(['integration'])
library;

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_guardian_next/app/child_context.dart'
    show ChildContextCard;
import 'package:edaya_guardian_next/app/workspace_shell.dart';
import 'package:edaya_guardian_next/design/components/components.dart';
import 'package:edaya_guardian_next/app/money.dart';
import 'package:edaya_guardian_next/features/fees/fee_widgets.dart';
import 'package:edaya_guardian_next/features/calendar/session_detail_page.dart';
import 'package:edaya_guardian_next/features/calendar/session_history_page.dart';
import 'package:edaya_guardian_next/features/context/student_context_controller.dart';
import 'package:edaya_guardian_next/features/fees/fees_page.dart';
import 'package:edaya_guardian_next/features/fees/models/fee_formatting.dart';
import 'package:edaya_shared/edaya_shared.dart' show lookupAppLocalizations;
import 'package:edaya_guardian_next/features/fees/payment_detail_page.dart';
import 'package:edaya_guardian_next/features/home/home_page.dart';
import 'package:edaya_guardian_next/features/inbox/inbox_routes.dart';
import 'package:edaya_guardian_next/features/inbox/message_detail_page.dart';
import 'package:edaya_guardian_next/features/scolarite/subject_grades_page.dart';
import 'package:edaya_integration_tests/edaya_integration_tests.dart';
import 'package:flutter/material.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'support/design_review_environment.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'support/guardian_probe_bundle.dart';
import 'support/guardian_widget_test_harness.dart';
import 'support/live_api_test_binding.dart';
import 'support/pump_guardian_page.dart';
import 'support/pump_until_found.dart';

Future<void> main() async {
  LiveApiWidgetTestBinding();
  tz.initializeTimeZones();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await loadDesignReviewFonts();
  });
  LevitFlutter.ensureInitialized();

  final skip = await resolveIntegrationSkipReason();
  if (skip != null) {
    testWidgets('guardian screens integration', (tester) async {}, skip: true);
    return;
  }

  group('guardian two children (ci-g1)', () {
    _mariamKoneSuite();
  });

  group('guardian multiple children (ci-g4)', () {
    _koffiYaoSuite();
  });
}

void _mariamKoneSuite() {
  late GuardianWidgetTestHarness harness;
  late GuardianProbeBundle probes;
  late PortalSession readSession;
  late PortalSession owner;

  setUpAll(() async {
    harness = await GuardianWidgetTestHarness.create();
    probes = await GuardianProbeBundle.load(harness);
    readSession = harness.portalSession!;
    owner = await PortalSession.signIn(
      config: IntegrationConfig.fromEnvironment().withSchoolOwnerEmail(),
      actorKind: 'staff',
      academicYearId: harness.profile!.academicYearId,
    );
  });

  setUp(() async {
    harness = await GuardianWidgetTestHarness.create(
      authenticatedSession: readSession,
    );
  });

  group('calendar', () {
    testWidgets(
      '[guardian-v2.calendarpage-shows-week-controls-and-seeded-sessions] CalendarPage shows week controls and seeded sessions',
      (tester) async {
        await openCalendarTab(tester, harness);
        await pumpUntilFound(tester, find.byTooltip('Semaine suivante'));

        expect(probes.sessionProbe, isNotNull);

        await pumpUntilCalendarHasSessions(
          tester,
          preferDay: probes.sessionProbe?.sessionDay,
        );
        expect(find.byType(LessonTimeline), findsOneWidget);
      },
    );

    testWidgets(
      '[guardian-v2.session-row-opens-session-detail-page] session row opens session detail page',
      (tester) async {
        final session = probes.sessionProbe;
        expect(session, isNotNull);

        await openCalendarTab(tester, harness);
        await pumpUntilCalendarHasSessions(
          tester,
          preferDay: session!.sessionDay,
        );

        await tapSessionRow(tester);
        await tester.pump();
        await pumpUntilFound(tester, find.byType(SessionDetailPage));
        await pumpUntilFound(
          tester,
          find.descendant(
            of: find.byType(SessionDetailPage),
            matching: find.byType(MobilePage),
          ),
        );
        expect(find.text('Séance introuvable'), findsNothing);
      },
    );

    testWidgets(
      '[guardian-v2.calendar.history] legacy Presence opens attendance with the saved record',
      (tester) async {
        // Open the same history window as the seeded daily attendance record.
        // Daily records belong to a `daily:<classGroupId>:<YYYY-MM-DD>` sheet.
        final saved = probes.attendance.firstWhere(
          (row) => '${row['sheetId']}'.startsWith('daily:'),
        );
        final previousClock = SchoolClock.sample;
        addTearDown(() => SchoolClock.sample = previousClock);
        SchoolClock.sample = DateTime.parse(
          (saved['sheetId'] as String).split(':').last,
        );
        await openAttendancePage(tester, harness);

        expect(find.text('Présences'), findsOneWidget);
        expect(
          harness
              .router
              .routeInformationProvider
              .value
              .uri
              .queryParameters['tab'],
          'history',
        );

        await pumpUntilFound(tester, find.byType(MobileRow));
        final history = tester
            .element(
              find.descendant(
                of: find.byType(SessionHistoryPage),
                matching: find.byType(MobilePage),
              ),
            )
            .levit
            .find<SessionHistoryController>();
        final entry = history.entries.value.singleWhere(
          (row) => row['kind'] == 'daily' && row['id'] == saved['id'],
        );
        expect(entry['attendance']['status'], saved['status']);
      },
    );
  });

  group('student switch', () {
    testWidgets(
      '[guardian-v2.context-sheet-switches-active-linked-student] context sheet switches active linked student',
      (tester) async {
        final switchProbe = probes.studentSwitchProbe;
        expect(switchProbe, isNotNull);

        await openCalendarTab(tester, harness);
        await openChildPicker(tester, harness);

        await tapAlternateStudent(tester, switchProbe!);

        await expectSwitchedStudent(tester, harness, switchProbe);
      },
    );
  });

  group('scolarité', () {
    testWidgets(
      '[guardian-v2.progress-overview] Progress overview shows programme progress from live API',
      (tester) async {
        expect(probes.academic.classSubjects, isNotEmpty);

        await pumpGuardianRoute(
          tester,
          harness,
          location: '/scolarite/progress',
        );

        await pumpUntilFound(
          tester,
          find.byType(MobileBar),
          timeout: const Duration(seconds: 45),
        );
        expect(find.byType(MobileBar), findsWidgets);
      },
    );

    testWidgets(
      '[guardian-v2.grade-detail-page-shows-assessed-title-from-live-api] grade detail page shows assessed title from live API',
      (tester) async {
        final entry = probes.firstGradedEntry;
        expect(
          entry,
          isNotNull,
          reason: 'The fixture must contain a published grade',
        );

        await pumpGuardianRoute(
          tester,
          harness,
          location: '/grade/${entry!.id}',
        );
        await pumpUntilFound(tester, find.byType(SubjectGradesPage));
        await pumpUntilFound(tester, find.text(entry.title));
        expect(find.text(entry.title), findsWidgets);
        expect(
          harness
              .router
              .routeInformationProvider
              .value
              .uri
              .queryParameters['mark'],
          entry.id,
        );
      },
    );

    testWidgets(
      '[guardian-v2.resultspage-lists-published-report-cards-when-present] ResultsPage lists published report cards when present',
      (tester) async {
        expect(
          probes.academic.reportCards,
          isNotEmpty,
          reason: 'The fixture must contain a published report card',
        );

        // The current calendar period may still have provisional results.
        final period = probes.academic.reportCards.first['periodId'] as String;
        expect(period, isNotEmpty);
        await pumpGuardianRoute(
          tester,
          harness,
          location:
              '/scolarite/notes?period=${Uri.encodeQueryComponent(period)}',
        );
        await pumpUntilFound(tester, find.text('Bulletin publié'));
        expect(find.text('Bulletin publié'), findsWidgets);
      },
    );
  });

  group('fees', () {
    testWidgets(
      '[guardian-v2.feespage-loads-billed-fees-from-the-live-api] FeesPage loads billed fees from the live API',
      (tester) async {
        await openFeesTab(tester, harness);
        await pumpUntilFound(tester, find.text('Reste à payer'));

        expect(
          probes.fees.studentCharges,
          isNotEmpty,
          reason: 'Required billing fixture',
        );
        final firstFeeName =
            probes.fees.studentCharges.first['label'] as String;
        expect(firstFeeName, isNotEmpty);
        await showSettledFees(tester);
        await pumpUntilFound(tester, find.text(firstFeeName));
        expect(find.text(firstFeeName), findsWidgets);
      },
    );

    testWidgets(
      '[guardian-v2.payment-detail-page-shows-fee-label-from-live-api] payment detail page shows fee label from live API',
      (tester) async {
        final payment = probes.firstPayment;
        expect(payment, isNotNull);

        await pumpGuardianRoute(
          tester,
          harness,
          location:
              '/payment/${payment!.id}?year=${harness.profile!.academicYearId}',
        );
        final labels = lookupAppLocalizations(harness.appLocale);
        final detail = find.byType(PaymentDetailPage);
        await pumpUntilFound(tester, detail);
        expect(
          harness
              .router
              .routeInformationProvider
              .value
              .uri
              .queryParameters['year'],
          harness.profile!.academicYearId,
        );
        await pumpUntilFound(
          tester,
          find.descendant(
            of: detail,
            matching: find.text(
              moneyText(
                tester.element(detail),
                payment.amount,
                payment.currency,
              ),
            ),
          ),
        );
        expect(
          find.descendant(
            of: detail,
            matching: find.text(formatPaymentKind(labels, payment.kind)),
          ),
          findsWidgets,
        );
        final fee = find.descendant(
          of: detail,
          matching: find.byWidgetPredicate(
            (widget) => widget is FeeFact && widget.label == 'Pour',
          ),
        );
        final chargeLabels = probes.fees.studentCharges
            .map((row) => row['label'])
            .toSet();
        expect(
          tester.widget<FeeFact>(fee).value.split(', '),
          everyElement(isIn(chargeLabels)),
        );
      },
    );
  });

  group('inbox', () {
    testWidgets(
      '[guardian-v2.inboxpage-lists-guardian-message-deliveries] InboxPage lists guardian message deliveries',
      (tester) async {
        await openInboxTab(tester, harness);

        expect(
          probes.inbox.deliveries,
          isNotEmpty,
          reason: 'Required inbox fixture',
        );
        final titles = probes.inbox.deliveries
            .map((delivery) => delivery['title'])
            .toSet();
        final visibleDeliveries = find.byWidgetPredicate(
          (widget) => widget is Text && titles.contains(widget.data),
        );
        await pumpUntilFound(tester, visibleDeliveries);
        expect(visibleDeliveries, findsWidgets);
        expect(
          visibleDeliveries.evaluate().length,
          lessThanOrEqualTo(probes.inbox.deliveries.length),
        );
      },
    );

    testWidgets(
      '[guardian-v2.message-detail-page-shows-delivery-title-from-live-api] message detail page shows delivery title from live API',
      (tester) async {
        final delivery = await createInboxFixture(
          owner,
          subjectId: harness.context!.authUserId,
          actorId: harness.context!.grants.actorId,
          actorKind: 'guardian',
        );
        expect(delivery['readAt'], isNull);
        final id = delivery['id'] as String;
        await pumpGuardianRoute(
          tester,
          harness,
          location: inboxMessagePath(id),
        );
        await pumpUntilFound(tester, find.byType(MessageDetailPage));
        final title = find.text(delivery['title'] as String);
        await pumpUntilFound(tester, title);
        expect(title, findsWidgets);
        await pumpUntilFound(tester, find.text('Integration message body'));
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        Map<String, dynamic> persisted;
        do {
          await tester.pump(const Duration(milliseconds: 100));
          persisted = await readSession.schoolClient.messageDeliveries.one({
            'id': id,
          });
        } while (persisted['status'] != 'read' &&
            DateTime.now().isBefore(deadline));
        expect(persisted['status'], 'read');
        expect(persisted['readAt'], isNotNull);
        expect(persisted['recipientId'], harness.context!.grants.actorId);
      },
    );
  });
}

void _koffiYaoSuite() {
  late GuardianWidgetTestHarness harness;
  late PortalSession readSession;

  setUpAll(() async {
    harness = await GuardianWidgetTestHarness.create(
      profile: GuardianPortalProfile.koffiYao,
    );
    readSession = harness.portalSession!;
  });

  setUp(() async {
    harness = await GuardianWidgetTestHarness.create(
      profile: GuardianPortalProfile.koffiYao,
      authenticatedSession: readSession,
    );
  });

  testWidgets(
    '[guardian-v2.multi-child-shell-loads-home-for-primary-student] multi-child shell loads home for primary student',
    (tester) async {
      await pumpGuardianShellUntil<HomePage>(tester, harness);

      expect(find.byType(WorkspaceShell), findsOneWidget);
      expect(find.byType(HomePage), findsOneWidget);
      expect(harness.context!.linkedStudents.length, greaterThan(1));
    },
  );

  testWidgets(
    '[guardian-v2.multi-child-calendar-shows-week-controls] multi-child calendar shows week controls',
    (tester) async {
      await openCalendarTab(tester, harness);
      await pumpUntilFound(tester, find.byTooltip('Semaine suivante'));
      expect(find.byTooltip('Semaine suivante'), findsOneWidget);
    },
  );

  testWidgets(
    '[guardian-v2.multi-child-fees-page-renders-summary] multi-child fees page renders summary',
    (tester) async {
      await openFeesTab(tester, harness);
      await pumpUntilFound(tester, find.byType(FeesPage));
      expect(find.byType(FeesPage), findsOneWidget);
      await pumpUntilFound(tester, find.text('Reste à payer'));
      expect(find.text('Reste à payer'), findsWidgets);
    },
  );
}

Future<void> expectSwitchedStudent(
  WidgetTester tester,
  GuardianWidgetTestHarness harness,
  GuardianStudentSwitchProbe probe,
) async {
  final card = find.byType(ChildContextCard);
  await pumpUntilFound(
    tester,
    find.descendant(of: card, matching: find.text(probe.alternateStudentName)),
  );
  expect(
    harness.scope.find<StudentContextController>().activeStudentId,
    probe.alternateStudentId,
  );
  expect(
    find.descendant(of: card, matching: find.text(probe.alternateStudentName)),
    findsOneWidget,
  );
  final alternate = harness.context!.linkedStudents.firstWhere(
    (row) => row['id'] == probe.alternateStudentId,
  );
  expect(alternate['id'], isNot(harness.profile!.primaryStudentId));
}
