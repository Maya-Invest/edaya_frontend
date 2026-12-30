import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_guardian_next/features/inbox/message_detail_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';

/// Leaves every request open, and fails a read that is stopped as HTTP does.
class _Transport implements Transport {
  final open = <(String, Completer<Object?>)>[];
  final stopped = <int>[];

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    final answer = Completer<Object?>();
    final index = open.length;
    open.add((path, answer));
    unawaited(
      options?.abortTrigger?.then((_) {
        if (answer.isCompleted) return;
        stopped.add(index);
        answer.completeError(StateError('Request aborted'));
      }),
    );
    return await answer.future as T;
  }
}

void main() {
  late _Transport transport;
  late LevitTestScope scope;
  late MessageDetailController controller;
  const message = {'id': 'm1', 'subjectId': 's1', 'title': 'Trip'};

  setUp(() async {
    transport = _Transport();
    scope = LevitTestScope();
    controller = scope.put(
      () => MessageDetailController(
        messageId: 'm1',
        schoolClient: () => createSchoolClient(transport),
      ),
    );
    await pumpEventQueue();
  });

  test('a newer read stops the older one without showing its error', () async {
    unawaited(controller.loadAndMarkRead());
    await pumpEventQueue();
    expect(transport.open, hasLength(2));
    expect(transport.stopped, [0]);
    expect(controller.errorMessage.value, isEmpty);

    transport.open[1].$2.complete({...message, 'status': 'read'});
    await pumpEventQueue();
    expect(controller.delivery.value?.title, 'Trip');
    expect(controller.errorMessage.value, isEmpty);
    await scope.dispose();
  });

  test('leaving stops the read, never what was being saved', () async {
    transport.open[0].$2.complete({...message, 'status': 'sent'});
    await pumpEventQueue();
    final (path, saving) = transport.open[1];
    expect(path, contains('mark-delivery-read'));

    final closing = scope.dispose();
    await pumpEventQueue();
    expect(transport.stopped, isEmpty);
    saving.complete({...message, 'status': 'read'});
    await closing;
    expect(controller.isClosed, isTrue);
  });
}
