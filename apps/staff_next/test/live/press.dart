import 'package:edaya_staff_next/core/session.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'server.dart';

/// Presses every button of every page of [paths], and of its first record.
///
/// It changes the demo school at random, so it needs a server that is thrown
/// away. It finds crashes and failed reads. The flow tests check results.
void press(List<String> paths, {required String name}) {
  testWidgets(
    'every button of the $name pages answers',
    (tester) async {
      final auth = (await tester.runAsync(() => signIn(owner)))!;
      await openApp(tester, '/', session: () => Session(auth), live: true);
      await idle(tester);
      final wrong = <String>{};
      final pressed = <String>{};

      void look(String step) {
        final error = tester.takeException();
        if (error != null) wrong.add('$step: ${'$error'.split('\n').take(4).join(' ')}');
        for (final type in [FailedState, ErrorWidget, LoadingState]) {
          for (final found in find.byType(type).evaluate()) {
            final widget = found.widget;
            wrong.add('$step: $type ${widget is FailedState ? widget.message : ''}');
          }
        }
        for (final found in find.byType(Notice).evaluate()) {
          final notice = found.widget as Notice;
          if (notice.tone == Tone.danger) debugPrint('!! $step: ${notice.text}');
        }
        for (final found in find.byType(SnackBar).evaluate()) {
          final text = find.descendant(
            of: find.byWidget(found.widget),
            matching: find.byType(Text),
          );
          if (text.evaluate().isNotEmpty) {
            debugPrint('>> $step: ${tester.widget<Text>(text.first).data}');
          }
        }
      }

      String? labelOf(Element button) {
        final widget = button.widget;
        if (widget is IconButton) return widget.tooltip;
        final text = find.descendant(of: find.byWidget(widget), matching: find.byType(Text));
        return text.evaluate().isEmpty ? null : tester.widget<Text>(text.first).data;
      }

      bool isButton(Widget w) =>
          (w is ButtonStyleButton && w.onPressed != null) ||
          (w is IconButton && w.onPressed != null);

      /// The buttons of the page, not of the menu beside it.
      List<(String, Widget)> buttons() => [
        for (final element in find.byWidgetPredicate(isButton).evaluate())
          if ((element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx > 240)
            if (labelOf(element) case final label?) (label, element.widget),
      ];

      Future<void> all(String address, String place) async {
        const skip = {'Close', 'Refresh', 'Next', 'Previous', 'Download', 'Go back', 'Clear'};
        for (var guard = 0; guard < 60; guard++) {
          await go(tester, address);
          final next = buttons()
              .where((b) => !skip.contains(b.$1) && !pressed.contains('$place|${b.$1}'))
              .firstOrNull;
          if (next == null) return;
          final (label, widget) = next;
          pressed.add('$place|$label');
          final step = '$place › $label';
          await tester.ensureVisible(find.byWidget(widget).first);
          await tester.pump();
          // The page was drawn again meanwhile: look for the button once more.
          if (find.byWidget(widget).evaluate().isEmpty) {
            pressed.remove('$place|$label');
            continue;
          }
          await tester.tap(find.byWidget(widget).first, warnIfMissed: false);
          await settle(tester);
          await idle(tester);
          debugPrint('.. $step → ${at(tester)}');
          look(step);
          // A form that opened: sent as it is, it either saves or explains.
          final send = find.descendant(
            of: find.byType(PanelForm),
            matching: find.byType(FilledButton),
          );
          if (send.evaluate().isNotEmpty) {
            if (tester.widget<FilledButton>(send.last).onPressed != null) {
              await tester.ensureVisible(send.last);
              await tester.tap(send.last, warnIfMissed: false);
              await settle(tester);
              await idle(tester);
              look('$step › send');
            }
          }
          while (find.byType(Dialog).evaluate().isNotEmpty ||
              find.byType(AlertDialog).evaluate().isNotEmpty) {
            Navigator.of(
              tester.element(find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog).first),
            ).pop();
            await settle(tester);
          }
        }
      }

      for (final path in paths) {
        await all(path, path);
        await go(tester, path);
        final lists = find.byWidgetPredicate((w) => w is RecordList).evaluate();
        if (lists.isEmpty) continue;
        final list = lists.first.widget as dynamic;
        if (list.onOpen == null || (list.items as List).isEmpty) continue;
        list.onOpen(list.items.first);
        await settle(tester);
        await idle(tester);
        final record = at(tester);
        final strips = find.descendant(
          of: find.byType(Inspector),
          matching: find.byWidgetPredicate((w) => w is TabStrip),
        );
        if (strips.evaluate().isEmpty) {
          await all(record, '$path record');
          continue;
        }
        final names = [...((strips.evaluate().first.widget as dynamic).tabs as Map).keys];
        for (final tab in names) {
          await go(tester, record);
          if (strips.evaluate().isEmpty) break;
          (strips.evaluate().first.widget as dynamic).onChanged(tab);
          await settle(tester);
          await idle(tester);
          await all(at(tester), '$path record');
        }
      }
      expect(wrong, isEmpty, reason: wrong.join('\n'));
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
