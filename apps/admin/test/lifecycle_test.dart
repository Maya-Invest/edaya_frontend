import 'dart:async';
import 'dart:convert';

import 'package:edaya_admin/app/feature_view.dart';
import 'package:edaya_admin/app/workspace_controller.dart';
import 'package:edaya_admin/features/operators/operators.dart';
import 'package:edaya_admin/main.dart';
import 'package:edaya_admin/routing/routes.dart';
import 'package:edaya_admin/session.dart';
import 'package:edaya_admin/shared/editors/editor.dart';
import 'package:edaya_admin/shared/lookup/school_lookup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_flutter/testing.dart';
import 'package:levit_monitor/levit_monitor.dart';

import 'admin_test.dart' show Fixture, account;

class _Delayed extends FeatureController {
  _Delayed(super.workspace, super.location);
  final reads = <Completer<Json>>[];
  final contexts = <LevitTaskContext>[];
  @override
  Future<Json> read(LevitTaskContext task) {
    contexts.add(task);
    final response = Completer<Json>();
    reads.add(response);
    return response.future;
  }
}

Future<AdminWorkspaceController> admit(LevitTestScope scope) async {
  final session = scope.put<AdminSession>(
    () => AdminSession(account(), transport: Fixture()),
  );
  await session.restore();
  return scope.put<AdminWorkspaceController>(
    () => AdminWorkspaceController(session, session.actor!),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final fail in [false, true]) {
    test(
      'superseded ${fail ? "failure" : "success"} cannot replace fresh data',
      () async {
        final scope = LevitTestScope();
        addTearDown(scope.dispose);
        final workspace = await admit(scope);
        final controller = scope.put<_Delayed>(
          () => _Delayed(
            workspace,
            AdminLocation(Uri.parse('/users'), workspace.user),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        final next = controller.refresh();
        await Future<void>.delayed(Duration.zero);
        expect(controller.contexts.first.isCancelled, isTrue);
        controller.reads.last.complete({'data': 'current'});
        await next;
        if (fail) {
          controller.reads.first.completeError(StateError('late'));
        } else {
          controller.reads.first.complete({'data': 'old'});
        }
        await Future<void>.delayed(Duration.zero);
        expect(
          (controller.result.value as LxSuccess<Json>).value['data'],
          'current',
        );
      },
    );
  }

  test(
    'same operator re-admission invalidates the old editor and its reply',
    () async {
      final scope = LevitTestScope();
      addTearDown(scope.dispose);
      final workspace = await admit(scope);
      final feature = scope.put<OperatorsController>(
        () => OperatorsController(
          workspace,
          AdminLocation(Uri.parse('/users'), workspace.user),
          workspace.session.client,
        ),
      );
      final editor = scope.put<EditorController>(
        () => EditorController(feature, 'USER_MANAGE', 'update', {}, true),
      );
      final reply = Completer<Json>();
      final submitted = Completer<void>();
      final result = editor.submit(() => {'name': 'old'}, (_) {
        submitted.complete();
        return reply.future;
      });
      await submitted.future;
      expect(
        await editor.submit(() => {}, (_) => throw StateError('duplicate')),
        isNull,
      );
      await workspace.session.restore();
      expect(workspace.session.actor!.id, workspace.user.id);
      expect(workspace.current, isFalse);
      reply.complete({'apiKey': 'never display'});
      expect(await result, isNull);
    },
  );

  test(
    'closed route removes its reactive graph and redacts private drafts',
    () async {
      await LevitDevTools.attach();
      addTearDown(LevitDevTools.detach);
      final scope = LevitTestScope();
      addTearDown(scope.dispose);
      final workspace = await admit(scope);
      final feature = scope.put<OperatorsController>(
        () => OperatorsController(
          workspace,
          AdminLocation(Uri.parse('/users'), workspace.user),
          workspace.session.client,
        ),
      );
      final editor = scope.put<EditorController>(
        () => EditorController(feature, 'USER_MANAGE', 'update', {
          'email': 'private-marker-initial',
        }, true),
      );
      editor.change('email', 'private-marker-updated');
      await Future<void>.delayed(Duration.zero);
      await LevitMonitor.flush();
      final live = (LevitMonitor.snapshot!['variables'] as List).cast<Map>();
      expect(live, isNotEmpty);
      expect(
        jsonEncode([LevitMonitor.history, LevitMonitor.snapshot]),
        isNot(contains('private-marker')),
      );
      await scope.dispose();
      await LevitMonitor.flush();
      expect(editor.isClosed, isTrue);
      expect(feature.isClosed, isTrue);
      expect(LevitMonitor.snapshot!['variables'], isEmpty);
      expect(workspace.session.allowNavigation, isNull);
    },
  );

  testWidgets('lookup close cancels a pending debounce', (tester) async {
    final scope = LevitTestScope();
    final fixture = Fixture();
    final session = scope.put<AdminSession>(
      () => AdminSession(account(), transport: fixture),
    );
    final lookup = scope.put<SchoolLookupController>(
      () => SchoolLookupController(session.client),
    );
    lookup.lookup('example');
    await scope.dispose();
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.paths, isEmpty);
  });

  testWidgets('lookup cancels debounce before waiting for in-flight I/O', (
    tester,
  ) async {
    final scope = LevitTestScope();
    final reply = Completer<Json>();
    final fixture = Fixture(lookup: reply.future);
    final session = scope.put<AdminSession>(
      () => AdminSession(account(), transport: fixture),
    );
    final lookup = scope.put<SchoolLookupController>(
      () => SchoolLookupController(session.client),
    );
    lookup.lookup('first');
    await tester.pump(const Duration(milliseconds: 230));
    expect(fixture.paths.single, endsWith('/schools/lookup'));
    lookup.lookup('second');
    final closing = scope.dispose();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.paths, hasLength(1));
    reply.complete({'items': <Json>[], 'total': 0});
    await tester.pump();
    await closing;
    expect(lookup.isDisposed, isTrue);
  });

  testWidgets(
    'selection borrows list scope, query and route changes close it',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final lifecycle = LScopeController();
      final fixture = Fixture();
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) {
            final session = scope.put<AdminSession>(
              () => AdminSession(account(), transport: fixture),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: const AdminApp(initialLocation: '/users'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Overview'), findsOneWidget);
      expect(tester.getSemantics(find.byTooltip('Sign out')).attached, isTrue);
      final finder = find.byType(FeaturePage<OperatorsController>);
      OperatorsController current() =>
          tester.widget<FeaturePage<OperatorsController>>(finder).controller;
      final router = GoRouter.of(tester.element(finder));
      final original = current();
      router.go('/users?operator=a');
      await tester.pumpAndSettle();
      expect(current(), same(original));
      expect(
        fixture.paths.where((path) => path == '/core/platform-users'),
        hasLength(1),
      );
      router.go('/users');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      router.go('/users?q=operator');
      await tester.pumpAndSettle();
      expect(original.isClosed, isTrue);
      final filtered = current();
      router.go('/account');
      await tester.pumpAndSettle();
      expect(filtered.isClosed, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
    },
  );
}
