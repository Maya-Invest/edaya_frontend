import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

class _Tab implements DraftStore {
  FormValues? saved;

  @override
  FormValues? read(String key) => saved;

  @override
  void write(String key, FormValues? values) => saved = values;
}

void main() {
  for (final edited in [false, true]) {
    testWidgets(
      'retain identity across equal defaults after an interrupted save (edited: $edited)',
      (tester) async {
        final tab = _Tab();
        final sent = <String>[];
        Future<void> show(String name) async {
          await tester.pumpWidget(
            LScope(
              key: UniqueKey(),
              name: 'draft',
              configure: (scope) => scope.put(() => Drafts(store: tab)),
              child: Lang(
                code: 'en',
                child: MaterialApp(
                  theme: edayaTheme(Brightness.light),
                  home: Scaffold(
                    body: PanelForm(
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
                  ),
                ),
              ),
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
