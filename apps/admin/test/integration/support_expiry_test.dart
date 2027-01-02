@Tags(['integration'])
library;

import 'package:edaya_admin/core/scope.dart';
import 'package:edaya_api_client/edaya_api_client.dart' show ApiError;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'server.dart';

void main() {
  testWidgets(
    '[admin.support.expiry] owner consent expires while the operator stays in the case',
    (tester) async {
      final data = Seeded(grantMinutes: 1);
      await tester.runAsync(data.fill);
      await enter(tester);

      Future<void> open(String id) async {
        tester.element(find.byType(Scaffold).first).nav.open('/support', {'id': id});
        await settle(tester);
        await idle(tester);
      }

      await open(data.consentCase);
      final read = find.widgetWithText(OutlinedButton, 'School summary');
      await wait(tester, read);
      await tap(tester, read);
      await wait(tester, find.text('Location'));

      // Platform grants use wall time. The fixture's Identity clock does not advance them.
      await tester.pump(const Duration(seconds: 62));
      expect(find.text('Location'), findsNothing);
      expect(read, findsNothing);
      expect(find.text('Request access'), findsOneWidget);
      expect(find.text('Accord du propriétaire'), findsOneWidget);
      await tester.runAsync(() async {
        await expectLater(
          data.admin.readSupport(command({'grantId': data.grant, 'action': 'school.summary'})),
          throwsA(isA<ApiError>().having((e) => e.status, 'status', 403)),
        );
      });
      await open(data.openCase);
      await open(data.consentCase);
      await wait(tester, find.text('Request access'));
      expect(read, findsNothing);
      expect(find.text('Location'), findsNothing);
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
