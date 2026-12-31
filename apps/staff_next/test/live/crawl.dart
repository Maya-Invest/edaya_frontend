import 'dart:io';

import 'package:edaya_staff_next/core/session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import '../walk.dart';
export '../walk.dart' show narrow, wide;
import 'server.dart';

/// Opens each of [paths], then every tab of its first record.
void crawl(List<String> paths, {Size size = wide, String name = ''}) {
  final who = Platform.environment['EDAYA_WHO'] ?? 'a.kone';
  final only = Platform.environment['EDAYA_ONLY'] ?? '';
  {
    testWidgets(
      '$name pages open for $who, ${size.width.toInt()} wide',
      (tester) async {
        final auth = (await tester.runAsync(() => signIn(demo(who))))!;
        await openApp(tester, '/', session: () => Session(auth), size: size, live: true);
        await idle(tester);
        final wrong = await walk(tester, paths.where((path) => path.contains(only)), size: size);
        expect(wrong, isEmpty, reason: wrong.join('\n'));
      },
      skip: skipReason != null,
      timeout: const Timeout(Duration(minutes: 12)),
    );
  }
}
