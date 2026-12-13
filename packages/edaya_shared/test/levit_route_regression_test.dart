import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'conversations_test.dart' as fixture;

class _Transport extends fixture.Transport {
  final sent = Completer<void>();
  final threadIds = <String>[];

  @override
  Future<T> request<T>(
    String method,
    String path, {
    api.TransportRequestOptions? options,
  }) async {
    if (path.endsWith('reply-conversation')) await sent.future;
    if (path.endsWith('get-conversation')) {
      final id = (options!.body as Map)['conversationId'] as String;
      threadIds.add(id);
      if (pending == null) {
        final data = fixture.thread(unread: false);
        (data['conversation'] as Map)
          ..['id'] = id
          ..['subject'] = 'Subject $id';
        return data as T;
      }
    }
    return super.request<T>(method, path, options: options);
  }
}

void main() {
  void check(
    String description,
    Future<void> Function(
      WidgetTester,
      GoRouter,
      _Transport,
      ConversationController,
    )
    scenario,
  ) {
    testWidgets(description, (tester) async {
      final transport = _Transport();
      final router = GoRouter(
        initialLocation: '/inbox/conversation/thread',
        routes: [
          GoRoute(
            path: '/inbox/conversation/:id',
            builder: (_, state) =>
                ConversationPage(conversationId: state.pathParameters['id']!),
          ),
        ],
      );
      addTearDown(router.dispose);
      final lifecycle = LevitScopeLifecycleController();
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) {
            scope.put<AppSessionController>(fixture.Session.new);
            scope.put<AppSettingsController>(() => AppSettingsController());
            scope.put<SchoolClientFactory>(
              () =>
                  () => api.createSchoolClient(transport),
            );
          },
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      try {
        await tester.pumpAndSettle();
        final first = tester
            .widget<ConversationActivity>(find.byType(ConversationActivity))
            .controller;
        expect(first.conversationId, 'thread');
        expect(first.detail.value, isNotNull, reason: first.error.value);
        await scenario(tester, router, transport, first);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await closeScopeLifecycleInTest(
          lifecycle,
          pump: tester.pump,
          runAsync: tester.runAsync,
        );
      }
    });
  }

  check('changing thread on the same route replaces the conversation owner', (
    tester,
    router,
    transport,
    first,
  ) async {
    final lateResponse = Completer<Map<String, dynamic>>();
    transport.pending = lateResponse;
    final previous = first.refresh();
    await tester.pump();
    transport.pending = null;
    Future<void> open(String id) async {
      router.go('/inbox/conversation/$id');
      await tester.pumpAndSettle();
      // Scope replacement awaits the previous controller's asynchronous disposal.
      for (
        var i = 0;
        i < 50 && find.text('Subject $id').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
    }

    await open('next');
    expect(
      tester
          .widget<ConversationPage>(find.byType(ConversationPage))
          .conversationId,
      'next',
    );
    final second = tester
        .widget<ConversationActivity>(find.byType(ConversationActivity))
        .controller;
    expect(second.conversationId, 'next');
    expect(first.isClosed, isTrue);
    expect(transport.threadIds.last, 'next');
    expect(find.text('Subject next'), findsOneWidget);
    expect(find.text('Subject thread'), findsNothing);
    lateResponse.completeError(api.ApiError(503, 'stale'));
    await previous;
    await tester.pumpAndSettle();
    expect(second.error.value, isEmpty);
    expect(find.text('Subject next'), findsOneWidget);

    final send = find.widgetWithText(
      FilledButton,
      lookupAppLocalizations(const Locale('en')).messagingSend,
    );
    await tester.enterText(find.byType(TextField), 'For the second thread');
    await tester.ensureVisible(send);
    transport.sent.complete();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(transport.commands.single['conversationId'], 'next');
    await open('thread');
    expect(second.isClosed, isTrue);
    expect(find.text('Subject thread'), findsOneWidget);
  });

  check('refreshing an existing thread shows progress and a failed refresh', (
    tester,
    router,
    transport,
    first,
  ) async {
    transport.pending = Completer<Map<String, dynamic>>();
    final refresh = first.refresh();
    await tester.pump();
    final showingProgress = find
        .byType(LinearProgressIndicator)
        .evaluate()
        .isNotEmpty;
    transport.pending!.completeError(api.ApiError(503, 'offline'));
    await refresh;
    await tester.pumpAndSettle();
    final message = lookupAppLocalizations(
      const Locale('en'),
    ).messagingUnavailable;
    expect(first.error.value, isNotEmpty);
    expect(find.text(message), findsOneWidget);
    expect(showingProgress, isTrue);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  check('reply composer prevents editing while a reply is in flight', (
    tester,
    router,
    transport,
    first,
  ) async {
    final reply = find.byType(TextField);
    final send = find.widgetWithText(
      FilledButton,
      lookupAppLocalizations(const Locale('en')).messagingSend,
    );
    await tester.enterText(reply, 'Question');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pump(const Duration(milliseconds: 100));
    final busy = first.sending.value;
    final fieldDisabled = tester.widget<TextField>(reply).enabled == false;
    final sendDisabled = tester.widget<FilledButton>(send).onPressed == null;
    transport.sent.complete();
    await tester.pumpAndSettle();
    expect(busy, isTrue);
    expect(fieldDisabled, isTrue);
    expect(sendDisabled, isTrue);
    expect(tester.widget<TextField>(reply).enabled, isTrue);
  });
}
