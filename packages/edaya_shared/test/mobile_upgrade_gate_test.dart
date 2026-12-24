import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'installed_build.dart';
import 'support/mobile_upgrade.dart';

void main() {
  for (final role in DemoRole.values) {
    testUpgradeActions(role);
  }

  testWidgets(
    'live startup retries on return from the store and admits the updated build',
    (tester) async {
      LevitFlutter.ensureInitialized();
      installed(defaultTargetPlatform, '41');
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            DemoHost(
              role: DemoRole.guardian,
              initial: null,
              prepareLive: () async {},
              builder: (_) => const SizedBox(key: Key('restored')),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Update required'), findsOneWidget);
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          installed(defaultTargetPlatform, '42');
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('restored')), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
        () => MockClient(
          (request) async => http.Response(
            '{}',
            200,
            headers: {
              if (request.headers['x-edaya-build'] == '41')
                'x-edaya-upgrade-minimum': '42',
            },
          ),
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
