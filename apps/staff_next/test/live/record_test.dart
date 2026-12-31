import 'dart:io';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff_next/core/clock.dart' as app;
import 'package:edaya_staff_next/core/session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recorded/tape.dart';
import '../support.dart';
import '../walk.dart';
import 'pages.dart';
import 'server.dart';

/// Records what the offline tests play back, only when EDAYA_RECORD is set.
void main() {
  for (final who in const ['a.kone', 'p.gbe']) {
    testWidgets(
      'records every page for $who',
      (tester) async {
        final recorder = Recorder();
        final auth = (await tester.runAsync(
          () => signIn(
            demo(who),
            client: AuthClient(baseUrl: api, client: recorder),
          ),
        ))!;
        app.clock = () => ordinaryDay;
        addTearDown(() => app.clock = DateTime.now);
        final session = await openApp(tester, '/', session: () => Session(auth), live: true);
        await idle(tester);
        final user = session.account!;
        final wrong = await walk(tester, everyPage);
        for (final path in extraPages) {
          await go(tester, path);
        }
        recorder.save(who, at: ordinaryDay, user: user);
        expect(wrong, isEmpty, reason: wrong.join('\n'));
      },
      skip: skipReason != null || Platform.environment['EDAYA_RECORD'] == null,
      timeout: const Timeout(Duration(minutes: 12)),
    );
  }
}
