import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const wide = Size(1440, 1000), narrow = Size(390, 844);

/// Opens each of [paths], then every tab of its first record. Returns what is
/// wrong: errors, pages that never load or failed, and raw technical text.
Future<List<String>> walk(WidgetTester tester, Iterable<String> paths, {Size size = wide}) async {
  final wrong = <String>[];

  Future<void> look(String name) async {
    await shot(tester, '${at(tester)}-${size.width.toInt()}');
    // Only the page: the menu is the same everywhere.
    final text = words(tester).split('@ecole-ci.edaya.dev | ').last;
    debugPrint('## $name [${at(tester)}]: ${text.length > 1500 ? text.substring(0, 1500) : text}');
    final error = tester.takeException();
    if (error != null) wrong.add('$name: ${'$error'.split('\n').take(3).join(' ')}');
    for (final type in [FailedState, ErrorWidget, LoadingState]) {
      if (find.byType(type).evaluate().isNotEmpty) wrong.add('$name: $type');
    }
    final raw = RegExp(
      r'\bci-(?!cocody)[a-z0-9-]+|\b[0-9a-f]{8}-[0-9a-f]{4}-|\b[A-Z]{3,}_[A-Z_]+|\b\d{4}-\d\d-\d\dT|\bnull\b',
    ).firstMatch(text);
    // Three records are about a reference, which support asks people for.
    final reference =
        name.contains('finance-checks') ||
        name.contains('notification-log') ||
        name.contains('tools/imports');
    if (raw != null && !reference) wrong.add('$name shows "${raw[0]}"');
  }

  Future<void> visit(String path) async {
    await go(tester, path);
    await look(path);
    final lists = find.byWidgetPredicate((w) => w is RecordList).evaluate();
    if (lists.isEmpty) return;
    final list = lists.first.widget as dynamic;
    if (list.onOpen == null || (list.items as List).isEmpty) return;
    list.onOpen(list.items.first);
    await settle(tester);
    await idle(tester);
    await look('$path record');
    Finder strips() => find.byWidgetPredicate((w) => w is TabStrip);
    for (var s = 0; s < strips().evaluate().length; s++) {
      final strip = strips().evaluate().elementAt(s).widget as dynamic;
      for (final name in (strip.tabs as Map).keys.toList()) {
        final now = strips().evaluate();
        if (s >= now.length) break;
        (now.elementAt(s).widget as dynamic).onChanged(name);
        await settle(tester);
        await idle(tester);
        await look('$path record › $name');
      }
    }
  }

  for (final path in paths) {
    await visit(path);
  }
  return wrong;
}
