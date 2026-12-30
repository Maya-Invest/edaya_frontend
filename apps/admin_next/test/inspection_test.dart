import 'dart:convert';
import 'dart:io';

import 'package:edaya_admin_next/main_inspect.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_devtools/levit_devtools.dart';
import 'package:levit_monitor/levit_monitor.dart';

import 'support.dart';

void main() {
  List<Map> live(String kind) => (LevitMonitor.snapshot![kind] as List).cast<Map>();

  testWidgets('inspection shows what is alive, hides private text and sees it leave', (
    tester,
  ) async {
    await tester.runAsync(() => AdminInspector.attach(token: ''));
    addTearDown(AdminInspector.detach);
    final status = (await tester.runAsync(LevitDevTools.status))!;
    expect(status.monitoring, isTrue);
    expect(status.devToolsAttached, isTrue);
    expect(status.webSocketConnections, isEmpty);

    await openApp(tester, '/organizations?new=1');
    await type(tester, 'name', 'Private draft name');
    await tester.runAsync(LevitMonitor.flush);
    expect(live('variables'), isNotEmpty);
    final seen = jsonEncode([LevitMonitor.history, LevitMonitor.snapshot]);
    // The operator, the draft and the records on screen are all private.
    for (final private in ['demo.edaya.test', 'Private draft name', 'organisation.test']) {
      expect(seen.contains(private), isFalse, reason: private);
    }

    await closeApp(tester);
    await tester.runAsync(LevitMonitor.flush);
    expect(live('variables').where((v) => v['ownerId'] != null), isEmpty);
  });

  test('the app and the demo never load the inspector', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || file.path.endsWith('main_inspect.dart')) continue;
      final source = file.readAsStringSync();
      for (final name in ['main_inspect', 'levit_devtools', 'levit_monitor']) {
        expect(source, isNot(contains(name)), reason: file.path);
      }
    }
  });
}
