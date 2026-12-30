import 'dart:async';

import 'package:edaya_admin_next/app/app.dart';
import 'package:edaya_admin_next/core/scope.dart';
import 'package:edaya_admin_next/core/session.dart';
import 'package:edaya_admin_next/demo/demo_api.dart';
import 'package:edaya_admin_next/demo/demo_auth.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/testing.dart';

LScopeController? _lifecycle;

/// Leaves the application and waits until everything it owned has finished. A
/// cleanup that fails, fails the test.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final lifecycle = _lifecycle;
  _lifecycle = null;
  if (lifecycle == null) return;
  await closeScopeLifecycleInTest(lifecycle, pump: tester.pump, runAsync: tester.runAsync);
}

/// Opens the real application over the demo backend, or over a [live] server.
Future<DemoApi> openApp(
  WidgetTester tester,
  String path, {
  DemoApi? api,
  AuthClient? live,
  bool signedIn = true,
  String language = 'en',
  Size size = const Size(1440, 1000),
}) async {
  await initializeDateFormatting('fr');
  await initializeDateFormatting('en');
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (live != null) {
    // The live binding lays out on its own surface, whatever the view says.
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  final backend = api ?? DemoApi(latency: Duration.zero);
  // A second visit in one test starts from nothing, as a new tab does.
  await closeApp(tester);
  final lifecycle = _lifecycle = LScopeController();
  addTearDown(() => closeApp(tester));
  late Session session;
  await tester.pumpWidget(
    LScope(
      name: 'test',
      lifecycle: lifecycle,
      configure: (scope) {
        configureServices(scope, () {
          session = live != null
              ? Session(live)
              : Session(
                  AuthClient(
                    baseUrl: 'http://demo.localhost',
                    client: demoAuthClient(signedIn: signedIn),
                  ),
                  transport: backend,
                );
          unawaited(session.restore());
          return session;
        });
      },
      child: Builder(
        builder: (context) {
          context.preferences.locale = language;
          return AdminApp(initialLocation: path);
        },
      ),
    ),
  );
  await settle(tester);
  return backend;
}

/// Loaders never stop animating, so waiting for stillness would hang.
Future<void> settle(WidgetTester tester, [int frames = 14]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first);
  await settle(tester);
}

Future<void> type(WidgetTester tester, String field, String text) async {
  await tester.enterText(find.byKey(ValueKey('field-$field')), text);
  await tester.pump();
}
