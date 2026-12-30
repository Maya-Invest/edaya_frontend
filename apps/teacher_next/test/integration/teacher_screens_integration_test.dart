@Tags(['integration'])
library;

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/mobile_design.dart' show MobileRow;
import 'package:edaya_integration_tests/edaya_integration_tests.dart';
import 'package:edaya_teacher_next/features/account/account_page.dart';
import 'package:edaya_teacher_next/features/classes/pupil_page.dart';
import 'package:edaya_teacher_next/features/context/teacher_context_controller.dart';
import 'package:edaya_teacher_next/features/home/home_page.dart';
import 'package:edaya_teacher_next/features/login/login_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'support/integration_test_lifecycle.dart';
import 'support/live_api_test_binding.dart';
import 'support/teacher_live_widget_test_harness.dart';

Future<void> until(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (tester.any(finder)) return;
  }
  final shown = tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data ?? text.textSpan?.toPlainText())
      .join(' | ');
  fail('Expected loaded teacher widget: $finder\nOn screen: $shown');
}

Future<void> main() async {
  LiveApiWidgetTestBinding();
  LevitFlutter.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  final skip = await resolveIntegrationSkipReason();
  if (skip != null) {
    testWidgets('teacher live suite disabled', (_) async {}, skip: true);
    return;
  }
  for (final profile in TeacherPortalProfile.demoCiProfiles) {
    group(profile.kind.name, () {
      late TeacherLiveWidgetTestHarness harness;
      late PortalSession readSession;
      setUpAll(() async {
        final baseline = await TeacherLiveWidgetTestHarness.create(
          profile: profile,
        );
        readSession = baseline.portalSession;
      });
      setUp(() async {
        harness = await TeacherLiveWidgetTestHarness.create(
          profile: profile,
          authenticatedSession: readSession,
        );
      });
      Future<void> mount(WidgetTester tester, String route) async {
        await resetIntegrationTestSurface(tester);
        await configureDesignReviewViewport(
          tester,
          DesignReviewFormFactor.phone,
        );
        addTearDown(() async {
          await resetIntegrationTestSurface(tester);
          await resetIntegrationTestViewport(tester);
        });
        await tester.pumpWidget(
          harness.buildRouterApp(tester, initialRoute: route),
        );
      }

      testWidgets(
        '[teacher-v2.${profile.kind.name}.bootstrap] loads assigned teaching context',
        (tester) async {
          await mount(tester, '/home');
          await until(tester, find.byType(HomePage));
          final context = harness.scope.find<TeacherContextController>();
          expect(context.teacherId.value, harness.context.grants.actorId);
          expect(context.errorMessage.value, isEmpty);
          expect(context.assignments.value, isNotEmpty);
          expect(
            context.assignments.value.map((a) => a.classGroupId),
            containsAll(profile.expectedClassGroupIds),
          );
          expect(
            context.assignments.value.any((a) => a.isHomeroom),
            profile.kind == TeacherPortalKind.homeroom,
          );
        },
      );

      if (profile.kind == TeacherPortalKind.subject) {
        testWidgets(
          '[teacher-v2.logbook.open-recorded] recorded logbook opens the lesson and returns to the recorded list',
          (tester) async {
            final page = await harness.portalSession.schoolClient
                .getTeacherLogbook({
                  'classGroupId': profile.primaryClassGroupId,
                  'classSubjectId': profile.expectedClassSubjectIds.first,
                  'view': 'recorded',
                });
            final rows = (page['items'] as List).cast<Map>();
            expect(
              rows,
              isNotEmpty,
              reason: 'The seeded offering has a recorded lesson.',
            );
            final first = rows.first;
            await mount(tester, '/progress');
            final tab = find.widgetWithText(Tab, 'Cahier de texte');
            await until(tester, tab);
            await tester.tap(tab);
            final tile = find.widgetWithText(
              MobileRow,
              first['displayLabel'] as String,
            );
            await until(tester, tile);
            await tester.tap(tile.first);
            final router = harness.scope.find<GoRouter>();
            await tester.pump();
            expect(
              router.routeInformationProvider.value.uri.path,
              '/session/${first['id']}',
            );
            expect(
              router.routeInformationProvider.value.uri.queryParameters['tab'],
              'logbook',
            );
            await until(tester, find.text('Appel').hitTestable());
            final back = find.byTooltip('Retour').hitTestable();
            await until(tester, back);
            await tester.tap(back);
            // The list stays mounted under the session route, so wait for the
            // route itself to return before checking where Back landed.
            final deadline = DateTime.now().add(const Duration(seconds: 30));
            while (router.routeInformationProvider.value.uri.path !=
                    '/progress' &&
                DateTime.now().isBefore(deadline)) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            await until(tester, tile);
            expect(router.routeInformationProvider.value.uri.path, '/progress');
          },
        );
      }

      testWidgets(
        '[teacher-v2.${profile.kind.name}.roster] opens a real assigned class and student',
        (tester) async {
          final rows = await harness.portalSession.schoolClient.enrollments
              .list(
                activeEnrollmentsForClass(
                  profile.primaryClassGroupId,
                  academicYearId: profile.academicYearId,
                ),
              );
          expect(rows, isNotEmpty, reason: 'Required enrolled-student fixture');
          final student = await harness.portalSession.schoolClient.students.get(
            rows.first['studentId'] as String,
          );
          final name = '${student['firstName']} ${student['lastName']}';
          await mount(
            tester,
            '/class-roll/${profile.primaryClassGroupId}/${student['id']}',
          );
          await until(tester, find.byType(PupilPage));
          await until(tester, find.text(name));
          expect(
            harness.scope
                .find<GoRouter>()
                .routeInformationProvider
                .value
                .uri
                .path,
            '/classes/${profile.primaryClassGroupId}/student/${student['id']}',
          );
        },
      );

      testWidgets(
        '[teacher-v2.${profile.kind.name}.account] shows authenticated account and profile',
        (tester) async {
          await mount(tester, '/home');
          final profileButton = find.byKey(const ValueKey('home-profile'));
          await until(tester, profileButton);
          await tester.tap(profileButton);
          await until(tester, find.text(profile.email));
          expect(find.byType(AccountPage), findsOneWidget);
          harness.scope.find<GoRouter>().go('/account/profile');
          await until(tester, find.byType(AccountProfilePage));
          await until(tester, find.text('Signature'));
          await tester.scrollUntilVisible(
            find
                .descendant(
                  of: find.byType(AccountProfilePage),
                  matching: find.text(profile.email),
                )
                .first,
            160,
            scrollable: find
                .descendant(
                  of: find.byType(AccountProfilePage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await until(tester, find.text(profile.email));
        },
      );

      testWidgets(
        '[teacher-v2.${profile.kind.name}.logout] logout returns to login and rejects session reuse',
        (tester) async {
          harness = await TeacherLiveWidgetTestHarness.create(profile: profile);
          await mount(tester, '/home');
          final profileButton = find.byKey(const ValueKey('home-profile'));
          await until(tester, profileButton);
          await tester.tap(profileButton);
          await until(tester, find.byType(Scrollable));
          await tester.scrollUntilVisible(
            find.text('Se déconnecter'),
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await until(tester, find.text('Se déconnecter'));
          await tester.ensureVisible(find.text('Se déconnecter'));
          await tester.tap(find.text('Se déconnecter'));
          await until(tester, find.byType(LoginPage));
          final session = await harness.portalSession.authClient.getSession();
          expect(session.data, isNull);
          harness.scope.find<GoRouter>().go('/classes');
          await tester.pump();
          await until(tester, find.byType(LoginPage));
          expect(find.byType(HomePage), findsNothing);
        },
      );
    });
  }
}
