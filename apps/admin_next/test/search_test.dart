import 'dart:async';

import 'package:edaya_admin_next/demo/demo_api.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// Holds back the answer to every school search until the test gives it.
class _SlowSearch extends DemoApi {
  _SlowSearch() : super(latency: Duration.zero);

  final held = <String, Completer<void>>{};
  final stopped = <String>[];

  @override
  Future<T> request<T>(String method, String path, {TransportRequestOptions? options}) async {
    final text = (options?.body as Map?)?['search'];
    if (path.endsWith('/schools/lookup') && text is String) {
      unawaited(options?.abortTrigger?.then((_) => stopped.add(text)));
      await (held[text] = Completer<void>()).future;
    }
    return super.request<T>(method, path, options: options);
  }
}

void main() {
  Future<_SlowSearch> openPalette(WidgetTester tester) async {
    final api = _SlowSearch();
    await openApp(tester, '/settings', api: api);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    return api;
  }

  /// Only one palette can be open, so each test closes the one it opened.
  Future<void> closePalette(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(Dialog), findsNothing);
  }

  testWidgets('an older search that fails late keeps the newer results', (tester) async {
    final api = await openPalette(tester);
    await tester.enterText(find.byType(TextField).last, 'horizon');
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'baobab');
    await settle(tester);
    expect(api.stopped, ['horizon']);

    api.held['baobab']!.complete();
    await settle(tester);
    expect(find.text('École primaire du Baobab'), findsOneWidget);

    api.held['horizon']!.completeError(ApiError(500, null));
    await settle(tester);
    expect(find.text('École primaire du Baobab'), findsOneWidget);
    await closePalette(tester);
  });

  testWidgets('clearing the text stops the search', (tester) async {
    final api = await openPalette(tester);
    await tester.enterText(find.byType(TextField).last, 'baobab');
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'b');
    await settle(tester);
    expect(api.stopped, ['baobab']);
    api.held['baobab']!.complete();
    await settle(tester);
    expect(find.text('École primaire du Baobab'), findsNothing);
    await closePalette(tester);
  });

  testWidgets('closing the palette stops the search', (tester) async {
    final api = await openPalette(tester);
    await tester.enterText(find.byType(TextField).last, 'baobab');
    await settle(tester);
    await closePalette(tester);
    expect(api.stopped, ['baobab']);
    api.held['baobab']!.complete();
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
