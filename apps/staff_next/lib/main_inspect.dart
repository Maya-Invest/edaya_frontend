// Debug-only entry point. The app never imports it.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import 'package:levit_monitor/levit_monitor.dart';

import 'core/rust_api.dart';
import 'main.dart' as staff;

/// The app with Levit DevTools attached. It only runs against a local API, so it
/// never shows a real school.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  await StaffInspector.attach();
  try {
    await staff.main();
  } catch (_) {
    await StaffInspector.detach();
    rethrow;
  }
}

abstract final class StaffInspector {
  /// With a [token], the session also reaches the MCP relay on this computer.
  static Future<void> attach({
    String token = const String.fromEnvironment('EDAYA_LEVIT_TOKEN'),
    int port = const int.fromEnvironment('EDAYA_LEVIT_PORT', defaultValue: 19210),
  }) async {
    if (!kDebugMode) throw UnsupportedError('Inspection requires debug mode.');
    if (!const {'127.0.0.1', 'localhost'}.contains(Uri.parse(apiUrl).host)) {
      throw UnsupportedError('Inspection requires a local API.');
    }
    if (port < 1 || port > 65535) throw RangeError.range(port, 1, 65535);
    final relay = token.isEmpty
        ? null
        : LevitWebSocketTransport.connect(
            'ws://127.0.0.1:$port/ws',
            appId: 'edaya-staff-next',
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
