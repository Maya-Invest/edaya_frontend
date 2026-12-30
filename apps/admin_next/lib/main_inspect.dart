// Debug-only entry point. Never import it from the app or the demo.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import 'package:levit_monitor/levit_monitor.dart';

import 'main_demo.dart' as demo;

/// The demo with Levit DevTools attached. It only ever shows invented schools.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  await AdminInspector.attach();
  try {
    await demo.main();
  } catch (_) {
    await AdminInspector.detach();
    rethrow;
  }
}

abstract final class AdminInspector {
  /// With a [token], the session also reaches the MCP relay on this computer.
  static Future<void> attach({
    String token = const String.fromEnvironment('EDAYA_LEVIT_TOKEN'),
    int port = const int.fromEnvironment('EDAYA_LEVIT_PORT', defaultValue: 19210),
  }) async {
    if (!kDebugMode) throw UnsupportedError('Inspection requires debug mode.');
    if (port < 1 || port > 65535) throw RangeError.range(port, 1, 65535);
    final relay = token.isEmpty
        ? null
        : LevitWebSocketTransport.connect(
            'ws://127.0.0.1:$port/ws',
            appId: 'edaya-admin-next-demo',
            token: token,
          );
    try {
      await LevitDevTools.attach(extraTransports: [?relay]);
      LevitTaskTelemetry.attach(emit: LevitMonitor.emitCustomEvent);
    } catch (_) {
      await relay?.close();
      rethrow;
    }
  }

  static Future<void> detach() async {
    LevitTaskTelemetry.detach();
    await LevitDevTools.detach();
  }
}
