import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/app/mobile_upgrade_gate.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'installed_build.dart';

void main() {
  for (final role in DemoRole.values) {
    testWidgets(
      '$role users see the correct store before the session mounts',
      (tester) async {
        final platform = defaultTargetPlatform;
        final ios = platform == TargetPlatform.iOS;
        installed(platform, '41');
        var mounted = false;
        Uri? opened;
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              MobileUpgradeGate(
                role: role,
                openStore: (uri) async {
                  opened = uri;
                  return true;
                },
                child: Builder(
                  builder: (context) {
                    mounted = true;
                    return const SizedBox();
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(mounted, isFalse);
            expect(find.text('Update required'), findsOneWidget);
            await tester.tap(
              find.text(ios ? 'Open the App Store' : 'Open Google Play'),
            );
            await tester.pumpAndSettle();
            expect(opened.toString(), switch ((role, ios)) {
              (DemoRole.guardian, false) =>
                'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.guardian',
              (DemoRole.teacher, false) =>
                'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.teacher',
              (DemoRole.guardian, true) =>
                'https://apps.apple.com/ca/app/edaya/id6834685070?l=fr-CA',
              (DemoRole.teacher, true) =>
                'https://apps.apple.com/ca/app/edaya-prof/id6834696139?l=fr-CA',
            });
          },
          () => MockClient(
            (_) async => http.Response(
              '{}',
              200,
              headers: {
                'x-edaya-upgrade-minimum': '42',
                'location': 'https://example.invalid/untrusted',
              },
            ),
          ),
        );
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets(
    'French store failure offers manual recovery and retry after suspension',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('fr')];
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      installed(defaultTargetPlatform, '1.0.41');
      var enabled = true;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MobileUpgradeGate(
              role: DemoRole.teacher,
              openStore: (uri) async => throw Exception('store unavailable'),
              child: const SizedBox(key: Key('live')),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Mise à jour requise'), findsOneWidget);
          final launch = find.text('Ouvrir l’App Store');
          await tester.ensureVisible(launch);
          await tester.tap(launch);
          await tester.pumpAndSettle();
          expect(find.textContaining('Recherchez EDaya Prof'), findsOneWidget);
          enabled = false;
          final retry = find.text('Réessayer');
          await tester.ensureVisible(retry);
          await tester.tap(retry);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('live')), findsOneWidget);
        },
        () => MockClient(
          (_) async => http.Response(
            '{}',
            200,
            headers: {if (enabled) 'x-edaya-upgrade-minimum': '42'},
          ),
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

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
