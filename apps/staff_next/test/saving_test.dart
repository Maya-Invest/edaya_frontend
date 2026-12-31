import 'dart:async';

import 'package:edaya_staff_next/core/scope.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'recorded/tape.dart';
import 'support.dart';

Finder _button(String label) => find.widgetWithText(FilledButton, label);

/// Fills the form that adds a discipline, a simple one that every kind of
/// answer can be tried on.
Future<Tape> _form(WidgetTester tester) async {
  final tape = Tape('a.kone');
  await openApp(tester, '/configuration/other/academic-disciplines?do=new', session: tape.session);
  await idle(tester);
  await type(tester, 'name', 'Robotique');
  await type(tester, 'shortName', 'ROB');
  return tape;
}

void main() {
  testWidgets('a lost answer keeps the form, and sending again repeats the same request', (
    tester,
  ) async {
    final tape = await _form(tester);
    tape.onCommand = (_) async => throw http.ClientException('cut');
    await tap(tester, _button('Add'));
    expect(find.textContaining('may or may not be saved'), findsOneWidget);
    expect(find.text('Robotique'), findsWidgets);
    tape.onCommand = null;
    await tap(tester, _button('Add'));
    await idle(tester);
    expect(tape.sent, hasLength(2));
    final [first, second] = tape.sent;
    expect(first.command, 'configure-academic-discipline');
    expect(second.body, first.body, reason: 'the server recognises it as the same change');
    expect(find.byType(PanelForm), findsNothing);
  });

  testWidgets('a refusal says why and changes nothing', (tester) async {
    final tape = await _form(tester);
    tape.onCommand = (_) async => Tape.json({'code': 'forbidden'}, 403);
    await tap(tester, _button('Add'));
    expect(find.textContaining('Your access does not allow this'), findsOneWidget);
    expect(find.byType(PanelForm), findsOneWidget);
  });

  testWidgets('two quick taps send once', (tester) async {
    final tape = await _form(tester);
    tape.onCommand = (sent) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return Tape.json(sent.body);
    };
    await tester.tap(_button('Add'));
    await tester.tap(_button('Add'), warnIfMissed: false);
    await settle(tester);
    await idle(tester);
    expect(tape.sent, hasLength(1));
  });

  testWidgets('leaving typed text asks first', (tester) async {
    final tape = await _form(tester);
    tester.element(find.byType(PanelForm)).nav.open('/dashboard');
    await settle(tester);
    expect(at(tester), startsWith('/configuration/other/academic-disciplines'));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tape.sent, isEmpty);
  });

  testWidgets('a required field is named before anything is sent', (tester) async {
    final tape = await _form(tester);
    await type(tester, 'name', '');
    await tap(tester, _button('Add'));
    expect(tape.sent, isEmpty);
    expect(find.byType(PanelForm), findsOneWidget);
  });

  testWidgets('a person without a right is told so, not shown an empty page', (tester) async {
    final tape = Tape('p.gbe');
    await openApp(tester, '/configuration/permission-profiles', session: tape.session);
    await idle(tester);
    expect(find.byType(RecordList<Json>), findsNothing);
    expect(words(tester), contains('access'));
    expect(tape.unknown, isEmpty, reason: 'nothing forbidden is even asked for');
  });

  testWidgets('an old address waits for the session, then opens the new one', (tester) async {
    for (final (path, shown) in [
      ('/configuration/subjects', 'Subjects and report cards'),
      ('/nowhere', 'This page does not exist'),
    ]) {
      final answer = Completer<void>();
      final tape = Tape('a.kone')..hold = answer.future;
      await openApp(tester, path, session: tape.session);
      expect(find.text('This page does not exist'), findsNothing, reason: path);
      expect(find.byType(Loader), findsWidgets, reason: path);
      answer.complete();
      await idle(tester);
      expect(find.text(shown), findsWidgets);
    }
  });
}
