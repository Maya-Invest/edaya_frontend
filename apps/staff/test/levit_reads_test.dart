import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'staff_test.dart' show Fixture;
import 'support/structure_fixture.dart';

class _Reads extends ReadController<String> {
  _Reads(StaffSession session) : super(session, session.work!);
  final calls = <({LevitTaskContext task, Completer<String> reply})>[];
  final _editing = LxVar(false);
  bool get editing => _editing.value;
  void edit() => _editing.value = true;

  @override
  Future<String> read(LevitTaskContext task) {
    final reply = Completer<String>();
    calls.add((task: task, reply: reply));
    return reply.future;
  }
}

class _Pages extends PagedRecordsController {
  _Pages(StaffSession session) : super(session, session.work!);
  final requests =
      <({int offset, LevitTaskContext task, Completer<RecordPage> reply})>[];
  @override
  bool get active => current;

  @override
  Future<RecordPage> fetchPage(int offset, LevitTaskContext task) {
    if (offset == 0) return Future.value(_page(['first'], 10));
    final reply = Completer<RecordPage>();
    requests.add((offset: offset, task: task, reply: reply));
    return reply.future;
  }
}

RecordPage _page(List<String> ids, int? next) => (
  items: [
    for (final id in ids) {'id': id},
  ],
  total: null,
  next: next,
);

Future<void> _tick() => Future<void>.delayed(Duration.zero);

Future<StaffSession> _admit(LevitTestScope scope) async {
  addTearDown(scope.close);
  final session = scope.put(() => StaffSession(Fixture().auth()));
  await session.restore();
  return session;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a superseded 401 cannot reset the current admission or newer data',
    () async {
      final scope = LevitTestScope();
      final session = await _admit(scope);
      final work = session.work;
      final page = scope.put(() => _Reads(session));
      await _tick();
      final old = page.calls.single;
      final current = scope.track(page.refresh());
      await _tick();
      expect(old.task.isCancelled, isTrue);
      page.calls.last.reply.complete('new');
      await current;
      old.reply.completeError(ApiError(401, null));
      await _tick();
      expect(page.data, 'new');
      expect(session.work, same(work));
      expect(session.admission.value, Admission.ready);
    },
  );

  test(
    'scope disposal aborts pending I/O and drains its transport error',
    () async {
      final scope = LevitTestScope();
      final session = await _admit(scope);
      final page = scope.put(() => _Reads(session));
      await _tick();
      final pending = page.calls.single;
      final closing = scope.close();
      await pending.task.cancelled;
      pending.reply.completeError(ApiError(503, null));
      await closing;
      expect(page.isDisposed, isTrue);
    },
  );

  test(
    'append retry uses the same server offset and refresh cancels an old page',
    () async {
      final scope = LevitTestScope();
      final session = await _admit(scope);
      final page = scope.put(() => _Pages(session));
      await _tick();
      final first = scope.track(page.loadMore());
      await page.loadMore();
      await _tick();
      page.requests.single.reply.completeError(ApiError(503, null));
      await first;
      expect(page.more, Continuation.failed);
      expect(page.data!.items.single['id'], 'first');
      final retry = scope.track(page.loadMore());
      await _tick();
      page.requests.last.reply.complete(_page(['first', 'second'], 20));
      await retry;
      expect(page.data!.items.map((row) => row['id']), ['first', 'second']);
      final stale = scope.track(page.loadMore());
      await _tick();
      expect(page.requests.map((call) => call.offset), [10, 10, 20]);
      final pending = page.requests.last;
      await page.refresh();
      expect(pending.task.isCancelled, isTrue);
      pending.reply.complete(_page(['obsolete'], null));
      await stale;
      await _tick();
      expect(page.more, Continuation.idle);
      expect(page.data!.items.single['id'], 'first');
      expect(page.data!.next, 10);
    },
  );

  testWidgets(
    'a successful result observes editor changes inside its own builder',
    (tester) async {
      final lifecycle = LevitScopeLifecycleController();
      late _Reads page;
      var builds = 0;
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) {
            final session = scope.put(
              () => StructureSession(StructureFixture().work()),
            );
            page = scope.put(() => _Reads(session));
          },
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                builds++;
                return result(
                  context,
                  page,
                  (row) => Text(page.editing ? 'edit' : row),
                );
              },
            ),
          ),
        ),
      );
      page.calls.single.reply.complete('row');
      await tester.pumpAndSettle();
      expect(find.text('row'), findsOneWidget);
      final before = builds;
      page.edit();
      await tester.pump();
      expect(find.text('edit'), findsOneWidget);
      expect(builds, before);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
      expect(page.isDisposed, isTrue);
    },
  );
}
