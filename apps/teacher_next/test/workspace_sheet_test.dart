import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_next/app/workspace_navigation.dart';
import 'package:edaya_teacher_next/app/teacher_page.dart';
import 'package:edaya_teacher_next/design/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../../tooling/flutter_integration/scope_cleanup.dart';

void main() {
  LevitFlutter.ensureInitialized();

  testWidgets('route replacement asks a dirty PopScope before leaving', (
    tester,
  ) async {
    final dirty = ValueNotifier(true);
    var prompts = 0;
    final router = GoRouter(
      initialLocation: '/calendar',
      routes: [
        workspaceRoute(
          path: '/calendar',
          builder: (_, _) => ValueListenableBuilder<bool>(
            valueListenable: dirty,
            builder: (_, value, _) => PopScope(
              canPop: !value,
              onPopInvokedWithResult: (popped, _) {
                if (!popped) prompts++;
              },
              child: const Scaffold(body: Text('Draft')),
            ),
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Home')),
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(dirty.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('fr'),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);
    expect(prompts, 1);
    dirty.value = false;
    await tester.pump();
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('routed editor returns its result and reload keeps its owner', (
    tester,
  ) async {
    String? result;
    final router = GoRouter(
      initialLocation: '/calendar',
      routes: [
        workspaceRoute(
          path: '/calendar',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showWorkspaceEditor<String>(
                  context: context,
                  title: 'Date',
                  builder: (_, finish) => TextButton(
                    onPressed: () => finish('selected'),
                    child: const Text('Select'),
                  ),
                );
              },
              child: const Text('Open date'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      LScope(
        lifecycle: closedWithTest(tester),
        name: 'routed-editor-test',
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open date'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    router.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsOneWidget);
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(result, 'selected');
    expect(find.text('Open date'), findsOneWidget);
    router.go('/calendar/editor');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/calendar');
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page says why a link could not be opened', (tester) async {
    final router = GoRouter(
      initialLocation: '/evaluations?notice=access',
      routes: [
        GoRoute(
          path: '/evaluations',
          builder: (_, _) =>
              const TeacherPage(title: 'Notes', child: Text('Assessments')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      LScope(
        lifecycle: closedWithTest(tester),
        name: 'workspace-access-notice-test',
        child: MaterialApp.router(
          theme: PrototypeTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final notice = find.text(
      'Ce dossier est indisponible ou vos droits d’accès ont changé.',
    );
    expect(notice, findsOneWidget);
    expect(find.text('Assessments'), findsOneWidget);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets('a short question over a tall form keeps what was typed', (
    tester,
  ) async {
    bool? answer;
    await tester.pumpWidget(
      LScope(
        lifecycle: closedWithTest(tester),
        name: 'short-question-test',
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWorkspaceEditor<void>(
                  context: context,
                  title: 'Form',
                  builder: (form, _) => Column(
                    children: [
                      const TextField(),
                      TextButton(
                        onPressed: () async {
                          final value = await showWorkspaceEditor<bool>(
                            context: form,
                            title: 'Question',
                            fitContent: true,
                            builder: (_, finish) => TextButton(
                              onPressed: () => finish(true),
                              child: const Text('Yes'),
                            ),
                          );
                          if (form.mounted) answer = value;
                        },
                        child: const Text('Ask'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final tall = tester.getSize(find.byType(WorkspaceSheet)).height;
    await tester.enterText(find.byType(TextField), 'typed');
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(WorkspaceSheet)).height,
      lessThan(tall / 2),
    );
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
    expect(find.text('typed'), findsOneWidget);
    expect(tester.getSize(find.byType(WorkspaceSheet)).height, tall);
  });

  testWidgets('editing preserves the invoking form inside one bottom sheet', (
    tester,
  ) async {
    var result = '';
    await tester.pumpWidget(
      LScope(
        lifecycle: closedWithTest(tester),
        name: 'single-sheet-test',
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWorkspaceEditor<void>(
                  context: context,
                  title: 'Record',
                  builder: (recordContext, _) => StatefulBuilder(
                    builder: (context, setState) => Column(
                      children: [
                        Text('Saved $result'),
                        TextButton(
                          child: const Text('Edit'),
                          onPressed: () async {
                            final value = await showWorkspaceEditor<String>(
                              context: recordContext,
                              title: 'Editor',
                              builder: (_, finish) => TextButton(
                                onPressed: () => finish('value'),
                                child: const Text('Save'),
                              ),
                            );
                            if (context.mounted && value != null) {
                              setState(() => result = value);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Saved value'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(result, 'value');
    expect(tester.takeException(), isNull);
  });
}
