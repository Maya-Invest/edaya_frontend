// Debug-only entry point. Never import this library from the release app.
import 'dart:async';
import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import 'package:levit_monitor/levit_monitor.dart';
import 'package:web/web.dart' as web;
import 'main.dart' as admin;
import 'session.dart';

Future<void> main() async {
  const token = String.fromEnvironment('EDAYA_LEVIT_TOKEN');
  const port = int.fromEnvironment('EDAYA_LEVIT_PORT', defaultValue: 19210);
  if (!kDebugMode ||
      !inspecting ||
      production ||
      token.isEmpty ||
      Uri.base.origin != 'http://127.0.0.1:14176' ||
      adminApi.origin != 'http://127.0.0.1:14987' ||
      adminApi.selected != 'configured') {
    throw StateError('Inspection requires the local debug fixture and relay.');
  }
  WidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  final ready = Completer<void>();
  final relay = LevitWebSocketTransport.connect(
    'ws://127.0.0.1:$port/ws',
    appId: 'edaya-admin-web',
    token: token,
    capacity: 4096,
    onReady: (_) {
      if (!ready.isCompleted) ready.complete();
    },
  );
  try {
    await LevitDevTools.attach(
      extraTransports: [relay],
      enableWorkerStatistics: true,
    );
    await ready.future.timeout(const Duration(seconds: 12));
    if (!(await LevitDevTools.status()).webSocketConnections.contains(true)) {
      throw StateError('Levit relay unavailable');
    }
    LevitTaskTelemetry.attach(emit: LevitMonitor.emitCustomEvent);
    web.window.addEventListener(
      'edaya-inspect-unmount',
      ((web.Event event) {
        runApp(const SizedBox.shrink());
      }).toJS,
    );
    admin.main();
  } catch (_) {
    LevitTaskTelemetry.detach();
    await LevitDevTools.detach();
    rethrow;
  }
}
