import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:edaya_staff_next/app/app.dart';
import 'package:edaya_staff_next/core/scope.dart';
import 'package:edaya_staff_next/core/session.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

/// Opens the real application with the given [session].
Future<Session> openApp(
  WidgetTester tester,
  String path, {
  required Session Function() session,
  String language = 'en',
  Size size = const Size(1440, 1000),
  bool live = false,
  bool dark = false,
}) async {
  await initializeDateFormatting('fr');
  await initializeDateFormatting('en');
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (live) {
    // The live binding lays out on its own surface, whatever the view says.
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  // A second visit in one test starts from nothing, as a new tab does.
  await closeApp(tester);
  final lifecycle = _lifecycle = LScopeController();
  addTearDown(() => closeApp(tester));
  late Session opened;
  await tester.pumpWidget(
    LScope(
      name: 'test',
      lifecycle: lifecycle,
      configure: (scope) => configureServices(scope, () {
        opened = session();
        unawaited(opened.restore());
        return opened;
      }),
      child: Builder(
        builder: (context) {
          context.preferences.locale = language;
          context.preferences.mode = dark ? 'dark' : 'light';
          return StaffApp(initialLocation: path);
        },
      ),
    ),
  );
  await settle(tester);
  return opened;
}

/// Loaders never stop animating, so waiting for stillness would hang.
Future<void> settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Waits until nothing on screen is loading.
Future<void> idle(WidgetTester tester) async {
  var still = 0;
  for (var i = 0; i < 160 && still < 3; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    still = loading() ? 0 : still + 1;
  }
}

bool loading() =>
    find.byType(LoadingState).evaluate().isNotEmpty ||
    // A bar with a value shows a share, not a wait.
    find.byWidgetPredicate((w) => w is ProgressIndicator && w.value == null).evaluate().isNotEmpty;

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

/// Goes to [address] as a link inside the application does.
Future<void> go(WidgetTester tester, String address) async {
  final uri = Uri.parse(address);
  tester.element(find.byType(Scaffold).first).nav.open(uri.path, uri.queryParameters);
  await settle(tester);
  await idle(tester);
}

String at(WidgetTester tester) => '${tester.element(find.byType(Scaffold).first).nav.location}';

String words(WidgetTester tester) => [
  for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? w.textSpan?.toPlainText(),
  for (final w in tester.widgetList<SelectableText>(find.byType(SelectableText))) w.data,
].nonNulls.where((text) => text.trim().isNotEmpty).join(' | ');

/// Saves what is on screen when EDAYA_SHOTS names a folder.
Future<void> shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['EDAYA_SHOTS'] ?? '';
  if (folder.isEmpty) return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final bytes = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    final file = name.replaceAll(RegExp('[^a-zA-Z0-9=]+'), '_');
    await File('$folder/$file.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}
