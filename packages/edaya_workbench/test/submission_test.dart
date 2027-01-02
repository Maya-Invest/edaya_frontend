import 'dart:async';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

class _Tab implements DraftStore {
  final saved = <String, FormValues?>{};

  @override
  FormValues? read(String key) => saved[key];

  @override
  void write(String key, FormValues? values) => saved[key] = values;
}

Future<void> _show(WidgetTester tester, Drafts drafts, Widget child) => tester.pumpWidget(
  LScope(
    key: UniqueKey(),
    name: 'draft',
    configure: (scope) => scope.put(() => drafts),
    child: Lang(
      code: 'en',
      child: MaterialApp(
        theme: edayaTheme(Brightness.light),
        home: Scaffold(body: child),
      ),
    ),
  ),
);

Widget _editors(Future<String?> Function(String) submit) => Row(
  children: [
    for (final key in ['student', 'guardian'])
      Expanded(
        child: PanelForm(
          draft: key,
          items: const [TextItem('name', 'Name')],
          submit: 'Create',
          onSubmit: (_) => submit(key),
          onDone: () {},
          onCancel: () {},
        ),
      ),
  ],
);

void main() {
  testWidgets('cancelling one panel leaves the other protected', (tester) async {
    final tab = _Tab();
    final drafts = Drafts(store: tab);
    await _show(tester, drafts, _editors((_) async => null));
    await tester.enterText(find.byType(TextField).first, 'Student');
    await tester.enterText(find.byType(TextField).last, 'Guardian');
    await tester.tap(find.text('Cancel').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(tab.read('student'), isNull);
    expect(tab.read('guardian')?['name'], 'Guardian');
    expect(drafts.dirty, isTrue);
  });

  testWidgets('a replacement draft cannot be discarded by an earlier prompt', (tester) async {
    final tab = _Tab()
      ..write('first', {'name': 'First'})
      ..write('next', {'name': 'Next'});
    final owner = Object();
    final drafts = Drafts(store: tab)..mark(owner, true, draft: 'first');
    await _show(tester, drafts, const Text('Editor'));
    final leave = drafts.confirmLeave(tester.element(find.text('Editor')));
    await tester.pumpAndSettle();
    drafts.mark(owner, true, draft: 'next');
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(await leave, isFalse);
    expect(tab.read('first')?['name'], 'First');
    expect(tab.read('next')?['name'], 'Next');
    expect(drafts.dirty, isTrue);
  });

  testWidgets('finishing one save cannot release another editor’s hold', (tester) async {
    final drafts = Drafts(store: _Tab());
    final first = Completer<String?>();
    final second = Completer<String?>();
    await _show(tester, drafts, _editors((key) => key == 'student' ? first.future : second.future));
    await tester.enterText(find.byType(TextField).first, 'Student');
    await tester.enterText(find.byType(TextField).last, 'Guardian');
    await tester.tap(find.text('Create').first);
    await tester.pump();
    await tester.tap(find.text('Create').last);
    await tester.pump();
    first.complete(null);
    await tester.pump();
    expect(drafts.saving, isTrue);
    expect(await drafts.confirmLeave(tester.element(find.byType(PanelForm).last)), isFalse);
    second.complete(null);
    await tester.pumpAndSettle();
    expect(drafts.saving, isFalse);
  });

  testWidgets('an unchanged form warns on browser departure until the save completes', (
    tester,
  ) async {
    final drafts = Drafts();
    final answer = Completer<String?>();
    await _show(
      tester,
      drafts,
      PanelForm(
        items: const [TextItem('name', 'Name', initial: 'Lunch')],
        submit: 'Create',
        onSubmit: (_) => answer.future,
        onDone: () {},
        onCancel: () {},
      ),
    );
    expect(drafts.shouldWarnOnUnload(), isFalse);
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(drafts.dirty, isFalse);
    expect(drafts.shouldWarnOnUnload(), isTrue);
    answer.complete(null);
    await tester.pumpAndSettle();
    expect(drafts.shouldWarnOnUnload(), isFalse);
  });

  testWidgets('a pending save blocks navigation and a refusal keeps the draft and request', (
    tester,
  ) async {
    final tab = _Tab();
    final drafts = Drafts(store: tab);
    final answer = Completer<String?>();
    final sent = <FormValues>[];
    Future<void> open(Drafts guard) => _show(
      tester,
      guard,
      PanelForm(
        draft: 'fee',
        items: const [TextItem('name', 'Name')],
        submit: 'Create',
        onSubmit: (values) {
          sent.add(values);
          return answer.future;
        },
        onDone: () {},
        onCancel: () {},
      ),
    );

    await open(drafts);
    await tester.enterText(find.byType(TextField), 'Lunch');
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(await drafts.confirmLeave(tester.element(find.byType(PanelForm))), isFalse);
    expect(find.byType(AlertDialog), findsNothing);
    answer.complete('Not accepted');
    await tester.pumpAndSettle();
    expect(find.text('Not accepted'), findsOneWidget);

    await open(Drafts(store: tab));
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    expect(sent.last[PanelForm.identity], isA<String>());
    expect(sent.last, sent.first);
  });

  for (final edited in [false, true]) {
    testWidgets(
      'retain identity across equal defaults after an interrupted save (edited: $edited)',
      (tester) async {
        final tab = _Tab();
        final sent = <String>[];
        Future<void> show(String name) async {
          await _show(
            tester,
            Drafts(store: tab),
            PanelForm(
              draft: 'fee',
              items: [TextItem('name', 'Name', initial: name)],
              submit: 'Create',
              onSubmit: (values) async {
                sent.add(values[PanelForm.identity] as String);
                return sent.length == 1 ? 'No answer' : null;
              },
              onDone: () {},
              onCancel: () {},
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> submit() async {
          await tester.tap(find.text('Create'));
          await tester.pumpAndSettle();
        }

        await show(edited ? 'Tuition' : 'Lunch');
        if (edited) await tester.enterText(find.byType(TextField), 'Lunch');
        await submit();
        await show('Lunch');
        await submit();
        expect(sent[1], sent.first);
        await show('Lunch');
        await submit();
        expect(sent[2], isNot(sent.first));
      },
    );
  }
}
