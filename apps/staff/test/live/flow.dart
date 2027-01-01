import 'dart:io';

import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import 'package:edaya_staff/core/scope.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'server.dart';

export 'package:edaya_api_client/edaya_api_client.dart' hide AuthTerms;
export 'package:edaya_staff/core/json.dart';

/// Declares one flow: a person works through the pages, and the test reads the
/// result back from the server.
void flow(
  String name,
  Future<void> Function(Flow flow) run, {
  String as = 'a.kone',
  bool exclusive = false,
}) => testWidgets(
  name,
  (tester) async {
    // One timetable proposal covers the whole school. Enrollment and other
    // concurrent edits invalidate it. Other flows can still run together.
    final auth = (await tester.runAsync(() async {
      final lock = await File('$mailbox.flows').open(mode: FileMode.append);
      addTearDown(lock.close);
      await lock.lock(exclusive ? FileLock.blockingExclusive : FileLock.blockingShared);
      return signIn(demo(as));
    }))!;
    final session = await openApp(tester, '/', session: () => Session(auth), live: true);
    await _ready(tester, session);
    await run(Flow(tester, session));
    expect(tester.takeException(), isNull);
  },
  skip: skipReason != null,
  timeout: const Timeout(Duration(minutes: 3)),
);

/// During admission the shell can briefly have no visible progress indicator.
Future<void> _ready(WidgetTester tester, Session session) async {
  for (var i = 0; i < 160 && session.admission.value == Admission.loading; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
  expect(session.admission.value, Admission.ready);
  await idle(tester);
}

class Flow {
  Flow(this.tester, this.session);
  final WidgetTester tester;
  Session session;
  final _toasts = <String>[];

  /// Distinct for every run, so a test can be repeated on the same school.
  final mark = DateTime.now().millisecondsSinceEpoch.toRadixString(36).substring(3).toUpperCase();

  Workspace get work => session.work!;
  SchoolClient get client => work.client;
  String get address => at(tester);

  /// The record that is open.
  String get id {
    final uri = Uri.parse(address);
    final at = uri.pathSegments;
    // A path ends with the record, or with the record and its section.
    return uri.queryParameters['id'] ??
        at.lastWhere((s) => s.contains('-') && RegExp(r'\d').hasMatch(s), orElse: () => at.last);
  }

  /// Signs in as somebody else of the school.
  Future<void> become(String name, {AuthClient? client}) async {
    final auth = (await tester.runAsync(() => signIn(demo(name), client: client)))!;
    session = await openApp(tester, '/', session: () => Session(auth), live: true);
    await _ready(tester, session);
  }

  Future<void> open(String address) async {
    await go(tester, address);
    _fine(address);
  }

  Finder _label(String label) => find.byWidgetPredicate(
    (w) => w is Text && w.data == label || w is Tooltip && w.message == label,
  );

  Future<void> see(String text) async {
    for (var i = 0; i < 100 && find.textContaining(text).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.textContaining(text), findsWidgets, reason: 'on $address: $page');
  }

  Future<void> press(String label, {bool first = false}) async {
    final target = _label(label);
    for (var i = 0; i < 80 && target.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    if (target.evaluate().isEmpty) {
      fail('No “$label” on $address: $page');
    }
    final chosen = first ? target.first : target.last;
    await tester.ensureVisible(chosen);
    await tester.pump();
    await tester.tap(chosen);
    await settle(tester);
    await idle(tester);
    _fine(label);
  }

  /// Fills a form by field name.
  Future<void> fill(Map<String, Object> values) async {
    for (final MapEntry(:key, :value) in values.entries) {
      final found = find.byKey(ValueKey('field-$key'));
      if (found.evaluate().isEmpty) {
        fail('No field $key on $address: $page');
      }
      switch (tester.widget(found.first)) {
        case TextField():
          await tester.enterText(found.first, '$value');
        case Switch(:final onChanged):
          onChanged!(value as bool);
        case DateField(:final onChanged) || TimeField(:final onChanged):
          onChanged('$value');
        case PickField(:final search, :final onChanged):
          final all = await search('');
          final pick =
              all.where((p) => p.id == value).firstOrNull ?? (await search('$value')).firstOrNull;
          if (pick == null) fail('$key offers nothing for “$value”');
          onChanged(pick);
        case ManyField(:final search, :final onChanged):
          final picks = await search('$value');
          if (picks.isEmpty) fail('$key offers nothing for “$value”');
          onChanged({picks.first.id: picks.first.label});
        default:
          tester.state<FormFieldState<Object?>>(found.first).didChange(value);
      }
      await settle(tester, 3);
    }
  }

  /// Chooses in the search box inside [T].
  Future<void> choose<T extends Widget>(String text) async {
    final field = tester.widget<ManyField>(
      find.descendant(of: find.byType(T), matching: find.byType(ManyField)),
    );
    final picks = await field.search(text);
    if (picks.isEmpty) fail('nothing found for “$text”');
    field.onChanged({...field.value, picks.first.id: picks.first.label});
    await settle(tester);
  }

  /// Types in the fields of [T], in the order they are shown.
  Future<void> typeIn<T extends Widget>(List<String> values) async {
    final fields = find.descendant(of: find.byType(T), matching: find.byType(TextField));
    for (final (i, value) in values.indexed) {
      await tester.enterText(fields.at(i), value);
      await tester.pump();
    }
  }

  /// Sends the open form or answers the open dialog, and requires success.
  Future<void> send(String label) async {
    final button = find.widgetWithText(FilledButton, label);
    for (var i = 0; i < 60 && button.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    if (button.evaluate().isEmpty) fail('No “$label” on $address: $page');
    await tester.ensureVisible(button.last);
    await tester.pump();
    await tester.tap(button.last, warnIfMissed: false);
    await settle(tester);
    for (var i = 0; i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await settle(tester);
    await idle(tester);
    _fine(label);
    final form = find.byType(PanelForm);
    if (form.evaluate().isNotEmpty) {
      final still = find.descendant(of: form, matching: find.widgetWithText(FilledButton, label));
      if (still.evaluate().isNotEmpty) fail('“$label” did not finish: $page');
    }
    debugPrint('done: $label');
  }

  /// What the page says, without the menu around it.
  String get page {
    final all = words(tester);
    final from = all.indexOf('@ecole-ci.edaya.dev | ');
    final text = from < 0 ? all : all.substring(from + 22);
    return text.length > 1300 ? '…${text.substring(text.length - 1300)}' : text;
  }

  void _fine(String step) {
    final error = tester.takeException();
    if (error != null) fail('$step: $error');
    final failed = find.byType(FailedState).evaluate();
    if (failed.isNotEmpty) {
      fail('$step on $address: ${(failed.first.widget as FailedState).message}');
    }
    for (final found in find.byType(Notice).evaluate()) {
      final notice = found.widget as Notice;
      if (notice.live && notice.tone == Tone.danger) fail('$step on $address: ${notice.text}');
    }
    for (final found in find.byType(SnackBar).evaluate()) {
      final text = find.descendant(of: find.byWidget(found.widget), matching: find.byType(Text));
      if (text.evaluate().isEmpty) continue;
      final said = '${tester.widget<Text>(text.first).data}';
      if (_toasts.lastOrNull != said) {
        _toasts.add(said);
        debugPrint('says: $said');
      }
    }
  }

  /// Reads until [test] holds, since some results arrive from the worker.
  Future<T> until<T>(Future<T> Function() read, bool Function(T value) test) async {
    var value = await read();
    for (var i = 0; i < 40 && !test(value); i++) {
      await settle(tester, 5);
      value = await read();
    }
    expect(test(value), isTrue, reason: '$value');
    return value;
  }
}
