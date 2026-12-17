import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'menu search keeps the same inset and height when clear appears',
    (tester) async {
      final input = TextEditingController();
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(focus.dispose);
      final edits = <String>[];
      var clears = 0;
      var commits = 0;
      Widget app() => MaterialApp(
        theme: edayaWebTheme(dark: true),
        home: Scaffold(
          body: SizedBox(
            width: Desk.sidebar - 2 * Desk.inset,
            child: DeskMenuSearch(
              controller: input,
              focusNode: focus,
              hint: 'Filtrer le menu',
              shortcut: 'Ctrl K',
              clearLabel: 'Effacer',
              onClear: input.text.isEmpty ? null : () => clears++,
              onChanged: edits.add,
              onSubmitted: () => commits++,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app());
      final field = find.byType(TextField);
      final before = tester.getRect(field);
      expect(before.height, greaterThanOrEqualTo(Desk.target));
      expect(find.text('Ctrl K'), findsOneWidget);
      await tester.enterText(field, 'élèves');
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(edits, ['élèves']);
      expect(tester.getRect(field), before);
      expect(find.text('Ctrl K'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(commits, 1);
      expect(clears, 1);
      expect(input.text, 'élèves', reason: 'Only the caller clears the input.');
    },
  );

  testWidgets('folded headings wrap and search headings leave traversal', (
    tester,
  ) async {
    var toggled = false;
    Widget app(bool filtering) => MaterialApp(
      theme: edayaWebTheme(dark: false),
      home: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(2),
            disableAnimations: true,
          ),
          child: SizedBox(
            width: Desk.sidebar - 2 * Desk.inset,
            child: DeskMenuHeading(
              title: 'Boîte de réception',
              expanded: filtering,
              onToggle: filtering ? null : () => toggled = true,
              activeLabel: 'Corrections',
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(false));
    expect(find.text('Corrections'), findsOneWidget);
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).duration,
      Duration.zero,
    );
    await tester.tap(find.text('Boîte de réception'));
    expect(toggled, isTrue);
    await tester.pumpWidget(app(true));
    expect(find.text('Corrections'), findsNothing);
    expect(find.byType(InkWell), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
