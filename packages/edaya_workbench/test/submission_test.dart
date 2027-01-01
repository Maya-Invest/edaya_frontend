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

void main() {
  testWidgets('cancelling one panel leaves the other protected', (tester) async {
    final tab = _Tab();
    final drafts = Drafts(store: tab);
    await _show(
      tester,
      drafts,
      Row(
        children: [
          for (final key in ['student', 'guardian'])
            Expanded(
              child: PanelForm(
                draft: key,
                items: [TextItem('name', 'Name')],
                submit: 'Create',
                onSubmit: (_) async => null,
                onDone: () {},
                onCancel: () {},
              ),
            ),
        ],
      ),
    );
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
