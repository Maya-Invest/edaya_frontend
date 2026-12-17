// Imported only by the two dedicated debug entry points.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import 'package:levit_monitor/levit_monitor.dart';

import 'src/demo/demo_store.dart';

Future<void> launchInspectedDemo(
  DemoRole role,
  Future<void> Function({
    required DemoStore inspectedDemo,
    required Future<void> Function() stopInspection,
  })
  launch,
) async {
  if (!kDebugMode) throw UnsupportedError('Inspection requires debug mode.');
  WidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  final demo = await DemoStore.resume(role) ?? await DemoStore.start(role);
  try {
    await DemoInspector.attach(role);
    await launch(inspectedDemo: demo, stopInspection: DemoInspector.detach);
  } catch (_) {
    await DemoInspector.detach();
    await demo.close();
    rethrow;
  }
}

abstract final class DemoInspector {
  static Future<void> attach(
    DemoRole role, {
    String token = const String.fromEnvironment('EDAYA_LEVIT_TOKEN'),
    int port = const int.fromEnvironment(
      'EDAYA_LEVIT_PORT',
      defaultValue: 19210,
    ),
  }) async {
    if (!kDebugMode) throw UnsupportedError('Inspection requires debug mode.');
    if (port < 1 || port > 65535) throw RangeError.range(port, 1, 65535);
    final relay = token.isEmpty
        ? null
        : LevitWebSocketTransport.connect(
            'ws://127.0.0.1:$port/ws',
            appId: 'edaya-${role.name}-demo',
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
