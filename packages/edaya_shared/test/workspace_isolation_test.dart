import 'package:edaya_shared/src/features/settings/app_settings_models.dart';
import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:go_router/go_router.dart';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Delay implements api.Transport {
  final response = Completer<String>();
  int calls = 0;

  @override
  Future<T> request<T>(
    String method,
    String path, {
    api.TransportRequestOptions? options,
  }) async {
    calls++;
    return await response.future as T;
  }
}

class _Draft extends LevitController with WorkspaceBound {}

class _Demo extends Fake implements DemoStore {
  int erased = 0;
  @override
  Future<void> erase() async => erased++;
  @override
  Future<void> close() async {}
}

class _Cleanup extends LevitController {
  final done = Completer<void>();
  int closes = 0;

  @override
  Future<void> onBeforeClose() async {
    closes++;
    await done.future;
    await super.onBeforeClose();
  }
}

void main() {
  testWidgets(
    'a child factory opens active demo documents and rejects stale clients',
    (tester) async {
      final scope = LevitTestScope();
      final identity = LxVar('pupil-a/year-a');
      addTearDown(identity.dispose);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()),
        ],
      );
      addTearDown(router.dispose);
      scope.put(() => router);
      scope.put<AuthClient>(() => DemoAuthClient(_Demo()));
      scope.put(() => WorkspaceContext(() => identity.value));
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.pumpAndSettle();
      try {
        for (final next in ['pupil-b/year-a', 'pupil-a/year-b', 'signed-out']) {
          final child = scope.scope.createScope('child-$next');
          registerSchoolClientFactory(
            child,
            getAcademicYearId: () => 'year-a',
            bindToWorkspace: true,
          );
          final create = child.find<SchoolClientFactory>();
          final active = create() as DemoSchoolClient;
          final document = active.openDocument!(
            'invoice-demo-amina',
            'Active invoice',
          );
          await tester.pumpAndSettle();
          expect(find.text('Active invoice'), findsOneWidget);
          router.pop();
          await tester.pumpAndSettle();
          await document;
          identity.value = next;
          identity.value = 'pupil-a/year-a';
          await active.openDocument!('invoice-demo-amina', 'Stale invoice');
          await tester.pump();
          expect(find.text('Stale invoice'), findsNothing);
          for (final stale in [active, create()]) {
            await expectLater(
              stale.runQuery('get-conversation', {}),
              throwsA(isA<StaleWorkspace>()),
            );
          }
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await scope.dispose();
      }
    },
  );

  for (final failed in [false, true]) {
    test(
      'a round trip between workspaces invalidates a late ${failed ? "failure" : "success"}',
      () async {
        final scope = LevitTestScope();
        addTearDown(scope.dispose);
        final selection = LxVar('first');
        addTearDown(selection.dispose);
        final context = scope.put(
          () => WorkspaceContext(() => selection.value),
        );
        final editor = scope.put(() => _Draft());
        final transport = _Delay();
        final client = WorkspaceTransport(transport, context.capture());
        final pending = expectLater(
          client.request<String>('POST', '/write'),
          throwsA(isA<StaleWorkspace>()),
        );
        selection.value = 'second';
        selection.value = 'first';
        expect(editor.workspaceExpired, isTrue);
        if (failed) {
          transport.response.completeError(StateError('old request'));
        } else {
          transport.response.complete('old value');
        }
        await pending;
        await expectLater(
          client.request<String>('POST', '/next'),
          throwsA(isA<StaleWorkspace>()),
        );
        expect(transport.calls, 1);
      },
    );
  }

  test('parallel mode scopes keep independent clocks and settings', () async {
    final live = LevitTestScope(), demo = LevitTestScope();
    addTearDown(live.dispose);
    addTearDown(demo.dispose);
    live.put(() => const SchoolClock());
    demo.put(() => const SchoolClock(demo: true));
    expect(SchoolClock.of(demo.scope).read(), SchoolClock.demoDate);
    expect(SchoolClock.of(live.scope).demo, isFalse);
    SharedPreferences.setMockInitialValues({});
    final first = live.put(
      () => AppSettingsController(initial: AppSettingsSnapshot.defaults),
    );
    final second = demo.put(
      () => AppSettingsController(
        prefix: 'demo.',
        initial: AppSettingsSnapshot.defaults,
      ),
    );
    await Future.wait([
      second.setTheme(ThemePreference.dark),
      second.setLanguage(LanguagePreference.fr),
    ]);
    expect(first.theme.value, ThemePreference.system);
    expect(second.theme.value, ThemePreference.dark);
    expect(
      (await AppSettingsStorage.load(prefix: 'demo.')).language,
      LanguagePreference.fr,
    );
  });

  testWidgets(
    'mode exit drains descendants once and retries setup without erasing twice',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final root = LevitTestScope();
      final demo = _Demo();
      int attempts = 0;
      final events = <String>[];
      final mode = root.put(
        () => DemoModeController(
          DemoRole.guardian,
          demo,
          () async {
            events.add('live');
            if (++attempts == 1) throw StateError('setup failed');
          },
          AppSettingsSnapshot.defaults,
          stopInspection: () async {
            events.add('stop:${demo.erased}');
          },
        ),
      );
      late _Cleanup cleanup;
      await tester.pumpWidget(
        LScope(
          name: 'demo',
          lifecycle: mode.lifecycle,
          configure: (scope) {
            cleanup = scope.createScope('editor').put(() => _Cleanup());
          },
          child: const SizedBox(),
        ),
      );
      final first = mode.switchMode('Retry');
      expect(identical(mode.switchMode('Retry'), first), isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(demo.erased, 0);
      cleanup.done.complete();
      await tester.pump();
      await first;
      expect(cleanup.closes, 1);
      expect(demo.erased, 1);
      expect(mode.transition.value.hasError, isTrue);
      final second = mode.retry();
      await tester.pump();
      await second;
      expect(mode.transition.value, isA<LxSuccess<void>>());
      expect(demo.erased, 1);
      expect(attempts, 2);
      await root.dispose();
      expect(events, ['stop:0', 'live', 'live']);
    },
  );
}
