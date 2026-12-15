import 'dart:convert';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'conversations_test.dart' as fixture;

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/levit_inspection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'package:levit_monitor/levit_monitor.dart';

class _Secret extends LevitController {
  final value = LxVar('private-marker-initial', isSensitive: true);
}

class _Work extends LevitController with LevitTasksMixin {
  Future<void> run() => runJoin<void>('inspection-test', (task) async {
    task.reportProgress(1);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'route inspection redacts initial and updated values and removes closed owners',
    () async {
      await DemoInspector.attach(DemoRole.guardian, token: '');
      addTearDown(DemoInspector.detach);
      final scope = LevitTestScope(name: 'private-route');
      final auth = AuthClient(
        baseUrl: 'http://localhost:9999',
        client: MockClient((_) async => http.Response('{}', 503)),
      );
      final session = scope.put<AppSessionController>(fixture.Session.new);
      final login = scope.put(
        () => LoginController(
          authClient: auth,
          session: session,
          defaultEmail: 'private-marker@example.test',
          onSignInSuccess: () async {},
        ),
      );
      final secret = scope.put(() => _Secret());
      final id = secret.value.id;
      Future<void> check() async {
        await LevitMonitor.flush();
        for (final payload in [
          jsonEncode(LevitMonitor.history),
          jsonEncode(LevitMonitor.snapshot),
        ]) {
          expect(payload, isNot(contains('private-marker')));
        }
      }

      try {
        expect(login.delivery.scope, same(login.scope));
        expect(login.delivery.scope, isNotNull);
        final status = await LevitDevTools.status();
        expect(status.monitoring, isTrue);
        expect(status.devToolsAttached, isTrue);
        expect(status.webSocketConnections, isEmpty);
        await check();
        login.changeOtp('private-marker-otp');
        secret.value.value = 'private-marker-next';
        expect(login.otp.value, 'private-marker-otp');
        await check();
        final variables = (LevitMonitor.snapshot!['variables'] as List)
            .cast<Map>();
        expect(variables.singleWhere((v) => v['id'] == id)['value'], '***');
      } finally {
        await scope.close();
      }
      await check();
      expect(login.delivery.isClosed, isTrue);
      expect(secret.isClosed, isTrue);
      expect(
        (LevitMonitor.snapshot!['variables'] as List).cast<Map>().any(
          (v) => v['id'] == id,
        ),
        isFalse,
      );
    },
  );

  for (final role in DemoRole.values) {
    test('${role.name} demo forwards tasks and stops inspection', () async {
      await DemoInspector.attach(role);
      final scope = LevitTestScope(name: 'demo-inspection');
      try {
        expect(LevitDevTools.isAttached, isTrue);
        final controller = scope.put(_Work.new);
        await controller.run();
        await LevitMonitor.flush();
        final events = jsonEncode(LevitMonitor.history);
        expect(events, contains('levit.tasks'));
        expect(events, contains('inspection-test'));
      } finally {
        await scope.close();
        await DemoInspector.detach();
      }
      expect(LevitDevTools.isAttached, isFalse);
      expect(LevitMonitor.snapshot, isNull);
    });
  }
}
