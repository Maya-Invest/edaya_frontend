import 'dart:io';

import 'package:edaya_guardian_next/app/prototype_app_root.dart';
import 'package:edaya_guardian_next/demo/demo_school_week.dart';
import 'package:edaya_guardian_next/design/components/lesson_timeline.dart';
import 'package:edaya_guardian_next/features/fees/fee_widgets.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/features/messaging/conversation_message_bubble.dart';
import 'package:edaya_shared/src/features/settings/app_settings_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as tz;
import '../../../tooling/flutter_integration/scope_cleanup.dart';

/// The offline demo runs the same controllers as a real account, so these
/// tests read each screen the way a family gets it.
void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting();
    LevitFlutter.ensureInitialized();
  });

  /// The database answers in real time, outside the test's clock.
  Future<void> settle(WidgetTester tester, [int turns = 12]) async {
    for (var i = 0; i < turns; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
      await settle(tester, 2);
    }
    expect(finder, findsWidgets);
  }

  Future<GoRouter> start(
    WidgetTester tester, {
    String language = 'fr',
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = scale
      ..localesTestValue = [Locale(language)];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    late DemoStore store;
    late AppSettingsSnapshot settings;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final folder = await Directory.systemTemp.createTemp('edaya-demo-');
      addTearDown(() => folder.delete(recursive: true));
      await databaseFactory.setDatabasesPath(folder.path);
      DemoStore.extendSeed = withSchoolWeek;
      store = await DemoStore.start(DemoRole.guardian);
      settings = await AppSettingsController.preload(prefix: store.prefix);
    });
    addTearDown(() => DemoStore.extendSeed = null);
    await tester.pumpWidget(
      LScope(
        lifecycle: closedWithTest(tester),
        child: DemoHost(
          role: DemoRole.guardian,
          initial: store,
          settings: settings,
          prepareLive: () async {},
          builder: (local) => PrototypeAppRoot(demo: local),
        ),
      ),
    );
    await waitFor(tester, find.text('Mathématiques'));
    await settle(tester);
    return tester
        .element(find.byType(MaterialApp).first)
        .levit
        .find<GoRouter>();
  }

  /// Text with every kind of space made plain.
  Finder says(String text) => find.byWidgetPredicate((widget) {
    final found = switch (widget) {
      Text(:final data?) => data,
      Text(:final textSpan?) => textSpan.toPlainText(),
      _ => null,
    };
    return found?.replaceAll(RegExp('[\u00a0\u202f]'), ' ') == text;
  });

  testWidgets('Home answers the questions a family opens it for', (
    tester,
  ) async {
    await start(tester);
    expect(find.text('En ce moment'), findsOneWidget);
    expect(find.text('6 cours aujourd’hui'), findsOneWidget);
    expect(says('Évaluation dans 2 jours : Français'), findsOneWidget);
    expect(says('59 000 FCFA'), findsOneWidget);
    expect(find.text('1 ligne de frais en retard'), findsOneWidget);
    expect(says('14 / 20'), findsOneWidget);
    expect(find.text('Provisoire'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a screen reader reaches the header above every page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SemanticsFinder control(String label) => find.semantics.byPredicate(
      (node) => node.label.contains(label) || node.tooltip.contains(label),
    );
    final router = await start(tester);
    expect(control('Amina Koné'), findsOne);
    expect(control('Passer à Youssef'), findsOne);
    expect(control('YK'), findsNothing);
    expect(control('Mon profil'), findsOne);
    expect(control('Frais à régler'), findsOne);
    for (final page in ['/calendar', '/fees', '/inbox']) {
      router.push(page);
      await settle(tester);
      expect(control('Retour'), findsOne, reason: page);
      expect(control('changer d’enfant'), findsOne, reason: page);
      router.pop();
      await settle(tester);
    }
    semantics.dispose();
  });

  testWidgets('the calendar shows the whole day, its breaks and roll call', (
    tester,
  ) async {
    final router = await start(tester);
    router.push('/calendar');
    await waitFor(tester, find.byType(LessonTimeline));
    // Lessons already over stay on the day.
    expect(find.text('Sciences de la vie et de la Terre'), findsWidgets);
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('1 h de pause'), findsOneWidget);

    await tester.tap(find.text('Présences').hitTestable());
    await waitFor(tester, find.textContaining('Absences et retards'));
    await waitFor(tester, find.textContaining('· Présent'));
    await tester.ensureVisible(find.textContaining('Absences et retards'));
    await tester.pump();
    await tester.tap(find.textContaining('Absences et retards'));
    await settle(tester);
    expect(find.textContaining('· Présent'), findsNothing);
    expect(find.text('Absent'), findsWidgets);
  });

  testWidgets('fees put what is late first and settled lines away', (
    tester,
  ) async {
    final router = await start(tester);
    router.push('/fees');
    await waitFor(tester, find.byType(ChargeRow));
    expect(
      tester
          .widgetList<ChargeRow>(find.byType(ChargeRow))
          .map((row) => row.charge.label),
      ['Cantine de novembre', 'Scolarité du trimestre', 'Transport scolaire'],
    );
    await tester.ensureVisible(find.text('1 ligne réglée'));
    await tester.pump();
    await tester.tap(find.text('1 ligne réglée'));
    await tester.pump();
    expect(find.byType(ChargeRow), findsNWidgets(4));
  });

  testWidgets('results open a subject with every mark in view', (tester) async {
    final router = await start(tester);
    router.push('/scolarite/notes');
    await waitFor(tester, find.text('La plus haute'));
    expect(find.text('La plus basse'), findsOneWidget);
    final subject = find.text('Français');
    await tester.ensureVisible(subject);
    await tester.pump();
    await tester.tap(subject);
    await waitFor(tester, find.text('Conjugaison'));
    expect(find.text('2 notes'), findsOneWidget);
    expect(says('15 / 20'), findsOneWidget);
  });

  testWidgets('the questionnaires arrive on a page already open', (
    tester,
  ) async {
    final router = await start(tester);
    router.push('/inbox/avis');
    await waitFor(tester, find.text('Avis des familles'));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is LinearProgressIndicator && widget.value == null,
      ),
      findsNothing,
    );
    expect(find.text('0 sur 2 complétés'), findsOneWidget);
    await tester.tap(find.text('Avis des familles'));
    final targets = find.text('Aminata Traoré · 6e A · Trimestre 1');
    await waitFor(tester, targets);
    expect(targets, findsNWidgets(2));
  });

  testWidgets('a conversation names its own child, not the selected one', (
    tester,
  ) async {
    final router = await start(tester);
    await tester.tap(find.byTooltip('Passer à Youssef Koné'));
    await waitFor(tester, find.byTooltip('Passer à Amina Koné'));
    router.push('/inbox/conversation/demo-thread');
    await waitFor(tester, find.text('Aminata Traoré · Amina Koné'));
    expect(find.text('Youssef Koné').hitTestable(), findsNothing);
    expect(find.textContaining('changer d’enfant'), findsNothing);
    router.pop();
    await settle(tester);
  });

  testWidgets('a reply joins the conversation and empties the field', (
    tester,
  ) async {
    final router = await start(tester);
    router.push('/inbox/conversation/demo-thread');
    await waitFor(tester, find.byType(ConversationMessageBubble));
    expect(find.text('Exercices de fractions'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Merci pour le suivi.');
    await tester.tap(find.byTooltip('Envoyer'));
    await waitFor(
      tester,
      find.widgetWithText(ConversationMessageBubble, 'Merci pour le suivi.'),
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    // The newest message sits under the older ones, above the field.
    expect(
      tester.getTopLeft(find.text('Merci pour le suivi.')).dy,
      greaterThan(
        tester
            .getTopLeft(find.text('Merci, nous les reprendrons ensemble.'))
            .dy,
      ),
    );
  });

  for (final (name, language, scale, size) in [
    ('in English', 'en', 1.0, const Size(390, 844)),
    ('at double text size on a narrow phone', 'fr', 2.0, const Size(320, 640)),
    ('on a tablet', 'fr', 1.0, const Size(1180, 820)),
  ]) {
    testWidgets('every screen fits $name', (tester) async {
      final router = await start(
        tester,
        language: language,
        scale: scale,
        size: size,
      );
      for (final path in [
        '/home',
        '/calendar',
        '/calendar?tab=history',
        '/session/demo-svt-a-2-2',
        '/scolarite/notes',
        '/scolarite/progress',
        '/fees',
        '/fees/fee/demo-amina-tuition',
        '/fees/payment/demo-amina-receipt',
        '/inbox',
        '/inbox?tab=notifications',
        '/inbox/conversation/demo-thread',
        '/inbox/avis',
        '/inbox/avis/demo-amina-survey',
        '/child',
        '/children',
        '/account',
        '/account/profile',
        '/settings',
      ]) {
        router.go(path);
        await settle(tester, 14);
        expect(tester.takeException(), isNull, reason: path);
        expect(find.byType(RouteErrorPage), findsNothing, reason: path);
      }
    });
  }
}
