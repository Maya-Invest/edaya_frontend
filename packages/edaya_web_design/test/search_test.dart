import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'search separates typing from submission and accepts route reset',
    (tester) async {
      final drafts = <String>[], commits = <String>[];
      Widget app(String initial) => MaterialApp(
        theme: edayaWebTheme(dark: false),
        home: Scaffold(
          body: DeskSearch(
            initial: initial,
            label: 'Find',
            submit: commits.add,
            onChanged: drafts.add,
          ),
        ),
      );
      await tester.pumpWidget(app('Ada'));
      await tester.enterText(find.byType(TextField), 'Aya');
      expect(drafts, ['Aya']);
      expect(commits, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      expect(commits, ['Aya']);
      await tester.pumpWidget(app(''));
      expect(find.text('Aya'), findsNothing);
      expect(drafts, ['Aya']);
    },
  );
}
