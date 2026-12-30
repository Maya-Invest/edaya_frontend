import 'dart:io';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/features/settings/app_settings_models.dart';
import 'package:edaya_teacher_next/app/prototype_app_root.dart';
import 'package:edaya_teacher_next/demo/demo_teaching_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../integration/support/design_review_environment.dart';
import '../../../../tooling/flutter_integration/scope_cleanup.dart';

/// The offline demo runs the same controllers as a real account, so tests on
/// it read each screen the way a teacher gets it: Tuesday 10 November 2026 at
/// 10:15, in the middle of a lesson in 6e A.
void useTeacherDemo() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting();
    LevitFlutter.ensureInitialized();
    // The test font is far wider than the real ones.
    await loadDesignReviewFonts();
  });
}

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
  final shown = tester
      .widgetList<Text>(find.byType(Text).hitTestable())
      .map((text) => text.data ?? text.textSpan?.toPlainText())
      .join(' | ');
  expect(finder, findsWidgets, reason: 'On screen: $shown');
}

Finder byKey(String key) => find.byKey(ValueKey(key));

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await waitFor(tester, finder);
  // A button waits for what is being saved.
  bool off(Widget w) => w is ButtonStyleButton && w.onPressed == null;
  for (var i = 0; i < 60 && tester.widgetList(finder).any(off); i++) {
    await settle(tester, 2);
  }
  if (finder.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(finder.last);
    await tester.pump();
  }
  await tester.tap(finder.hitTestable().last);
  await settle(tester, 8);
}

Future<GoRouter> startTeacherDemo(
  WidgetTester tester, {
  String language = 'fr',
  double scale = 1,
  bool dark = false,
  Size size = const Size(390, 844),
  Key? key,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher
    ..textScaleFactorTestValue = scale
    ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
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
    DemoStore.extendSeed = withTeachingWeek;
    store = await DemoStore.start(DemoRole.teacher);
    settings = await AppSettingsController.preload(prefix: store.prefix);
  });
  addTearDown(() => DemoStore.extendSeed = null);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: LScope(
        lifecycle: closedWithTest(tester),
        child: DemoHost(
          role: DemoRole.teacher,
          initial: store,
          settings: settings,
          prepareLive: () async {},
          builder: (local) => PrototypeAppRoot(demo: local),
        ),
      ),
    ),
  );
  await waitFor(tester, byKey('home-calendar'));
  await settle(tester);
  return demoScope(tester).find<GoRouter>();
}

LevitContext demoScope(WidgetTester tester) =>
    tester.element(find.byType(MaterialApp).first).levit;
