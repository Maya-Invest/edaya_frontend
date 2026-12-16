// Dedicated local fixture entry point. Never imported from the normal app.
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import 'package:levit_monitor/levit_monitor.dart';
import 'main.dart' as staff;
import 'services/rust_api.dart';

Future<void> main() async {
  const token = String.fromEnvironment('EDAYA_LEVIT_TOKEN');
  const port = int.fromEnvironment('EDAYA_LEVIT_PORT', defaultValue: 19210);
  if (!kDebugMode ||
      !const bool.fromEnvironment('STAFF_INSPECT') ||
      Uri.base.origin != 'http://127.0.0.1:14177' ||
      apiUrl != 'http://127.0.0.1:14986' ||
      port < 1 ||
      port > 65535) {
    throw StateError('Inspection requires the local Staff debug fixture.');
  }
  WidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  final relay = token.isEmpty
      ? null
      : LevitWebSocketTransport.connect(
          'ws://127.0.0.1:$port/ws',
          appId: 'edaya-staff-web',
          token: token,
        );
  try {
    await LevitDevTools.attach(extraTransports: [?relay]);
    LevitTaskTelemetry.attach(emit: LevitMonitor.emitCustomEvent);
    staff.main();
  } catch (_) {
    LevitTaskTelemetry.detach();
    await LevitDevTools.detach();
    rethrow;
  }
}
