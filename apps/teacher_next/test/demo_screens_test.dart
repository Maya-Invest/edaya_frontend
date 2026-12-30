import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/features/messaging/conversation_message_bubble.dart';
import 'package:edaya_teacher_next/features/report_cards/report_comment_page.dart';
import 'package:edaya_teacher_next/features/session/roll_call.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/teacher_demo.dart';

/// Text with every kind of space made plain.
Finder says(String text) => find.byWidgetPredicate((widget) {
  final found = switch (widget) {
    Text(:final data?) => data,
    Text(:final textSpan?) => textSpan.toPlainText(),
    _ => null,
  };
  return found?.replaceAll(RegExp('[\u00a0\u202f]'), ' ') == text;
});

void main() {
  useTeacherDemo();

  testWidgets('Home says what is happening and what is left to do', (
    tester,
  ) async {
    await startTeacherDemo(tester);
    expect(find.text('En ce moment · encore 45 min'), findsOneWidget);
    expect(find.text('6e A · Mathématiques'), findsOneWidget);
    expect(find.text('5 cours aujourd’hui'), findsOneWidget);
    expect(find.text('Appel du jour à faire'), findsOneWidget);
    expect(find.text('Appel à terminer'), findsOneWidget);
    expect(find.text('3 cahiers de texte à remplir'), findsOneWidget);
    expect(find.text('Notes à soumettre'), findsOneWidget);
    expect(find.textContaining('5 appréciations'), findsNothing);
    await tapOn(tester, find.text('3 de plus'));
    expect(find.text('Réduire'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a task on Home opens the very thing it names', (tester) async {
    final router = await startTeacherDemo(tester);
    await tapOn(tester, byKey('task-/classes/demo-class-b/attendance'));
    expect(router.state.uri.path, '/classes/demo-class-b/attendance');
    await tapOn(tester, byKey('roll-mark-remaining'));
    await tapOn(tester, byKey('roll-finish'));
    await waitFor(tester, find.text('Appel terminé.'));
    router.pop();
    await settle(tester);
    // Done, so it left the list.
    expect(byKey('task-/classes/demo-class-b/attendance'), findsNothing);
  });

  testWidgets('a screen reader reaches the header above every page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SemanticsFinder control(String label) => find.semantics.byPredicate(
      (node) => node.label.contains(label) || node.tooltip.contains(label),
    );
    final router = await startTeacherDemo(tester);
    expect(control('Mon profil'), findsOne);
    await tester.ensureVisible(find.text('Mes classes'));
    await settle(tester, 4);
    expect(
      find.semantics.byPredicate(
        (node) => RegExp(r'^5e A\s+Mathématiques').hasMatch(node.label),
      ),
      findsOne,
    );
    for (final page in ['/calendar', '/evaluations', '/progress', '/inbox']) {
      router.push(page);
      await settle(tester);
      expect(control('Retour'), findsOne, reason: page);
      router.pop();
      await settle(tester);
    }
    semantics.dispose();
  });

  testWidgets('one page of marks from the first score to handing in', (
    tester,
  ) async {
    final router = await startTeacherDemo(tester);
    router.push('/evaluations?assessment=demo-c-symetrie');
    await waitFor(tester, find.text('5 sur 8 notés'));
    expect(
      tester.widget<ButtonStyleButton>(byKey('marks-submit')).onPressed,
      isNull,
    );
    final empty = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          '${w.key}'.contains('score-') &&
          w.controller!.text.isEmpty,
    );
    while (empty.evaluate().isNotEmpty) {
      await tester.ensureVisible(empty.first);
      await tester.enterText(empty.first, '12,5');
      await tester.pump();
    }
    await tapOn(tester, byKey('marks-save'));
    await waitFor(tester, find.text('8 sur 8 notés'));
    await tapOn(tester, byKey('marks-submit'));
    await waitFor(tester, find.text('Notes rendues'));
    expect(byKey('marks-save'), findsNothing);
    expect(find.textContaining('12,50/20'), findsWidgets);
  });

  for (final direct in [true, false]) {
    testWidgets(
      'a new evaluation opens its marks, ${direct ? 'by address' : 'from the list'}',
      (tester) async {
        final router = await startTeacherDemo(tester);
        router.go(direct ? '/evaluations/create' : '/evaluations');
        if (!direct) await tapOn(tester, byKey('new-evaluation'));
        await waitFor(tester, byKey('create-evaluation'));
        await settle(tester, 10);
        await tester.enterText(find.byType(TextField).first, 'Contrôle 3');
        await tapOn(tester, byKey('create-evaluation'));
        await waitFor(tester, find.text('0 sur 8 notés').hitTestable());
        await waitFor(tester, byKey('marks-save').hitTestable());
        router.pop();
        await waitFor(tester, byKey('new-evaluation').hitTestable());
      },
    );
  }

  testWidgets('leaving unsaved marks asks first', (tester) async {
    final router = await startTeacherDemo(tester);
    router.push('/evaluations?assessment=demo-c-symetrie');
    final score = find.byWidgetPredicate(
      (w) => w is TextField && '${w.key}'.contains('score-'),
    );
    await waitFor(tester, score);
    await tester.enterText(score.first, '3');
    await tester.pump();
    await tapOn(tester, find.byTooltip('Retour'));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(score, findsWidgets);
    expect(router.state.uri.queryParameters['assessment'], 'demo-c-symetrie');
  });

  testWidgets('comments follow one another down the class', (tester) async {
    final router = await startTeacherDemo(tester);
    router.push('/report-cards');
    await waitFor(tester, find.text('5 appréciations sur 8'));
    final row = find.byWidgetPredicate(
      (w) => '${w.key}'.contains("report-demo-"),
    );
    await tapOn(tester, row.first);
    await waitFor(tester, find.byType(ReportCardCommentPage));
    String pupil() => tester
        .widget<ReportCardCommentPage>(find.byType(ReportCardCommentPage))
        .rosterId;
    final first = pupil();
    final field = find.byWidgetPredicate(
      (w) => w is TextField && '${w.key}'.contains('comment-'),
    );
    await waitFor(tester, field);
    await tester.enterText(field.first, 'Trimestre sérieux.');
    await tapOn(tester, byKey('comment-next'));
    await settle(tester);
    expect(find.byType(ReportCardCommentPage), findsOneWidget);
    expect(pupil(), isNot(first));
  });

  testWidgets('a reply joins the conversation and empties the field', (
    tester,
  ) async {
    final router = await startTeacherDemo(tester);
    router.push('/inbox/conversation/demo-thread-b');
    await waitFor(tester, find.byType(ConversationMessageBubble));
    await tester.enterText(find.byType(TextField), 'Merci pour votre message.');
    await tapOn(tester, find.byTooltip('Envoyer'));
    await waitFor(
      tester,
      find.widgetWithText(
        ConversationMessageBubble,
        'Merci pour votre message.',
      ),
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a class with one register a day has no roll per lesson', (
    tester,
  ) async {
    final router = await startTeacherDemo(tester);
    router.push('/classes/demo-class-b');
    await waitFor(tester, byKey('class-register'));
    await tapOn(tester, byKey('class-register'));
    expect(router.state.uri.path, '/classes/demo-class-b/attendance');
    await waitFor(tester, find.byType(RollCall));
    router.go('/classes/demo-class-c');
    await waitFor(tester, byKey('class-marks'));
    expect(byKey('class-register'), findsNothing);
  });

  for (final (name, language, scale, dark, size) in [
    ('in English', 'en', 1.0, false, const Size(390, 844)),
    (
      'at double text size on a narrow phone',
      'fr',
      2.0,
      false,
      const Size(320, 640),
    ),
    ('on a tablet in the dark', 'fr', 1.0, true, const Size(1180, 820)),
  ]) {
    testWidgets('every screen fits $name', (tester) async {
      final router = await startTeacherDemo(
        tester,
        language: language,
        scale: scale,
        dark: dark,
        size: size,
      );
      for (final path in [
        '/home',
        '/calendar',
        '/calendar?tab=history',
        '/calendar?tab=history&show=todo',
        '/session/demo-math-a-lesson-1',
        '/session/demo-math-a-lesson-1?tab=logbook',
        '/session/demo-c-10-480?tab=logbook',
        '/classes/demo-class-a',
        '/classes/demo-class-b',
        '/classes/demo-class-c',
        '/classes/demo-class-c/student/demo-c-pupil-1',
        '/classes/demo-class-b/attendance',
        '/progress',
        '/progress?tab=logbook',
        '/incidents',
        '/incidents/new',
        '/incidents/demo-class-b/demo-incident',
        '/incidents/demo-class-b/demo-incident?mode=facts',
        '/incidents/demo-class-b/demo-incident?mode=follow',
        '/evaluations',
        '/evaluations?view=average',
        '/evaluations?assessment=demo-c-symetrie',
        '/evaluations?assessment=demo-math-a-submitted',
        '/evaluations/create',
        '/evaluations/avis',
        '/evaluations/avis/demo-math-feedback',
        '/report-cards',
        '/inbox',
        '/inbox/new',
        '/inbox/conversation/demo-thread-b',
        '/account',
        '/account/profile',
        '/settings',
      ]) {
        router.go(path);
        await settle(tester, 10);
        expect(tester.takeException(), isNull, reason: path);
        expect(find.byType(RouteErrorPage), findsNothing, reason: path);
      }
    });
  }
}
