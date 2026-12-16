import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'related heading keeps disclosure, count and commands usable at 200% text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final events = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: edayaWebTheme(dark: false, compact: true),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(Desk.group),
              child: DeskCollectionToolbar(
                heading: 'Historique des invitations',
                expanded: false,
                onToggle: () => events.add('expand'),
                summary: '3 invitations',
                primary: OutlinedButton(
                  onPressed: () => events.add('resend'),
                  child: const Text('Renvoyer'),
                ),
                menu: DeskCollectionMenu(
                  label: 'Actions',
                  commands: {'Révoquer': () => events.add('revoke')},
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getRect(find.text('3 invitations')).top,
        greaterThan(
          tester.getRect(find.text('Historique des invitations')).bottom,
        ),
      );
      expect(find.text('Révoquer'), findsNothing);
      await tester.tap(find.text('Historique des invitations'));
      await tester.tap(find.text('Renvoyer'));
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Révoquer'));
      await tester.pumpAndSettle();
      expect(events, ['expand', 'resend', 'revoke']);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, scale) in [(1100.0, 1.0), (390.0, 1.0), (320.0, 2.0)]) {
    testWidgets('collection controls at width $width and scale $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 880);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final input = TextEditingController(text: 'Bamba');
      addTearDown(input.dispose);
      final actions = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: edayaWebTheme(dark: scale > 1, compact: true),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(Desk.group),
              child: DeskCollectionToolbar(
                search: DeskSearchField(
                  field: input,
                  label: 'Search students',
                  submit: actions.add,
                  onChanged: (_) {},
                ),
                primary: FilledButton(
                  onPressed: () => actions.add('Add'),
                  child: const Text('Add'),
                ),
                filter: DeskFilterMenu(
                  label: 'Filter',
                  active: 0,
                  children: [
                    DeskFilterChoice(
                      label: 'Class',
                      values: const {'': 'All classes', 'a': '6e A'},
                      value: '',
                      onChanged: actions.add,
                    ),
                  ],
                ),
                summary: '30 records',
                menu: DeskCollectionMenu(
                  label: 'Table actions',
                  commands: {'Columns': () => actions.add('columns')},
                ),
              ),
            ),
          ),
        ),
      );
      final summary = find.text('30 records');
      final tools = find.byTooltip('Table actions');
      expect(summary, findsOneWidget);
      expect(
        tester.getCenter(tools).dy,
        closeTo(tester.getCenter(find.text('Add')).dy, 1),
      );
      expect(tester.getRect(tools).right, lessThanOrEqualTo(width));
      expect(find.byIcon(Icons.arrow_forward), findsNothing);
      if (scale == 1) {
        expect(
          tester.getCenter(find.text('Filter')).dy,
          closeTo(tester.getCenter(find.byType(TextField)).dy, 1),
        );
      }
      if (width == 1100) {
        expect(
          tester.getCenter(tools).dy,
          closeTo(tester.getCenter(summary).dy, 1),
        );
        expect(
          tester.getRect(tools).left,
          greaterThan(tester.getRect(summary).right),
        );

        expect(
          tester.getCenter(tools).dy,
          closeTo(tester.getCenter(find.byType(TextField)).dy, 1),
        );
      }
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(actions, ['Add']);
      expect(find.text('Class'), findsNothing);
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Class'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('6e A'));
      await tester.pumpAndSettle();
      expect(actions, ['Add', 'a']);
      expect(input.text, 'Bamba');
      await tester.tap(tools);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Columns'));
      await tester.pumpAndSettle();
      expect(actions.last, 'columns');
      expect(tester.takeException(), isNull);
    });
  }
}
