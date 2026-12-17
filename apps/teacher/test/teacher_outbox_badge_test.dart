import 'package:levit_flutter/levit_testing.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart' as api;

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_v2/features/offline/teacher_outbox_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class DelayedSummaryStore extends InMemoryTeacherOutboxStore {
  Completer<void>? gate;

  @override
  Future<TeacherOutboxSummary> summary() async {
    final result = await super.summary();
    await gate?.future;
    return result;
  }
}

class _MarkTransport implements api.Transport {
  final writes = <Map<String, dynamic>>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    api.TransportRequestOptions? options,
  }) async {
    writes.add(Map<String, dynamic>.from(options!.body as Map));
    return <String, dynamic>{} as T;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'two reconnects preserve rejected legacy work and send numeric zero once',
    () async {
      final store = InMemoryTeacherOutboxStore(), transport = _MarkTransport();
      final controllerScope = LevitTestScope();
      final controller = controllerScope.put(
        () => TeacherOutboxController(
          outboxStore: store,
          schoolClient: () => api.createSchoolClient(transport),
        ),
      );
      addTearDown(controllerScope.close);

      for (final (id, kind, payload) in [
        ('zero', TeacherOutboxKind.mark, {'score': 0, 'mentionId': 'old'}),
        ('mention', TeacherOutboxKind.mark, {'mentionId': 'old'}),
        (
          'activity',
          TeacherOutboxKind.attendance,
          {'activitySessionId': 'retired'},
        ),
      ]) {
        await store.enqueue(
          buildTeacherOutboxEntry(
            id: id,
            kind: kind,
            idempotencyKey: id,
            payload: payload,
          ),
        );
      }
      expect(await controller.syncPending(), 1);
      expect(await controller.syncPending(), 0);
      expect(transport.writes, [
        {'score': 0},
      ]);
      expect(
        controller.conflicts.value.map((e) => e.id),
        unorderedEquals(['mention', 'activity']),
      );
      expect(
        controller.conflicts.value.every(
          (e) => e.state == TeacherOutboxState.rejected,
        ),
        isTrue,
      );
      expect((await store.findEntry('mention'))!.payload, {'mentionId': 'old'});
    },
  );
  test(
    'switching profiles clears the badge and discards a late count',
    () async {
      TeacherOutboxContext profile(String actor) => TeacherOutboxContext(
        origin: 'https://school.example',
        subjectId: actor,
        actorId: actor,
        actorKind: 'teacher',
        schoolId: 'school',
        academicYearId: 'year',
      );
      final store = DelayedSummaryStore();
      final a = profile('a'), b = profile('b');
      var current = a;
      final time = DateTime.utc(2026, 11, 18);
      final controller = TeacherOutboxController(
        outboxStore: store,
        schoolClient: () => throw StateError('Badge is offline'),
        context: () => current,
      );
      store.bindContext(a);
      for (final state in [
        TeacherOutboxState.pending,
        TeacherOutboxState.conflict,
      ]) {
        await store.enqueue(
          TeacherOutboxEntry(
            id: state.name,
            idempotencyKey: state.name,
            kind: TeacherOutboxKind.attendance,
            payload: const {},
            state: state,
            attemptCount: 0,
            createdAt: time,
            updatedAt: time,
          ),
        );
      }
      await controller.refreshSummary();
      expect(controller.summary.value.pendingCount, greaterThan(0));
      expect(controller.conflicts.value.single.id, 'conflict');
      final initialCount = controller.summary.value.pendingCount;
      final wait = store.gate = Completer<void>();
      current = b;
      final delayed = controller.refreshSummary();
      expect(controller.conflicts.value, isEmpty);
      expect(controller.summary.value.pendingCount, 0);
      await Future<void>.delayed(Duration.zero);
      store.gate = null;
      current = a;
      await controller.refreshSummary();
      wait.complete();
      await delayed;
      expect(controller.summary.value.pendingCount, initialCount);
      expect(controller.conflicts.value.single.id, 'conflict');
    },
  );
}
