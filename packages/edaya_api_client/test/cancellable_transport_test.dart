import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Answers everything and remembers which requests can be stopped.
class _Recorder implements Transport {
  final triggers = <String, Future<void>?>{};

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    triggers['$method $path'] = options?.abortTrigger;
    return (path.endsWith('/list') ? <Object?>[] : <String, dynamic>{}) as T;
  }
}

void main() {
  test('stops reads and never a change', () async {
    final recorder = _Recorder();
    final cancelled = Completer<void>();
    final client = createSchoolClient(recorder).cancelledBy(cancelled.future);

    await client.students.list();
    await client.students.one({'id': 'a'});
    await client.students.count();
    await client.students.get('a');
    await client.runQuery('get-something', {});
    await client.runGetQuery('/core/something', {'id': 'a'});
    expect(recorder.triggers.values, everyElement(same(cancelled.future)));

    recorder.triggers.clear();
    await client.runCommand('save-something', {});
    await client.updateBusinessPreferences({});
    await client.requestRoute<Object?>(
      'POST',
      '/core/entities/students/batch-save',
    );
    expect(recorder.triggers, hasLength(3));
    expect(recorder.triggers.values, everyElement(isNull));
  });

  test('recognises the reads of the platform', () {
    bool read(String path) =>
        CancellableTransport.isRead('POST', '/core/platform/$path');
    expect(read('schools/lookup'), isTrue);
    expect(read('organizations/list'), isTrue);
    for (final change in [
      'schools/update',
      'support/reply',
      'accounts/revoke-sessions',
      'integrations/rotate',
    ]) {
      expect(read(change), isFalse, reason: change);
    }
  });

  test('keeps the trigger a caller already passes', () async {
    final recorder = _Recorder();
    final own = Completer<void>();
    final client = createSchoolClient(
      recorder,
    ).cancelledBy(Completer<void>().future);
    await client.runGetQuery('/core/x', {}, abortTrigger: own.future);
    var stopped = false;
    unawaited(recorder.triggers.values.single!.then((_) => stopped = true));
    await pumpEventQueue();
    expect(stopped, isFalse);
    own.complete();
    await pumpEventQueue();
    expect(stopped, isTrue);
  });

  test('the request on the wire is aborted', () async {
    final cancelled = Completer<void>();
    final sent = Completer<http.BaseRequest>();
    final client = createSchoolClient(
      HttpTransport(
        baseUrl: 'https://school.test',
        client: MockClient.streaming((request, _) async {
          sent.complete(request);
          await (request as http.Abortable).abortTrigger;
          throw http.RequestAbortedException(request.url);
        }),
      ),
    ).cancelledBy(cancelled.future);
    final read = client.runQuery('get-something', {});
    final failure = expectLater(
      read,
      throwsA(isA<http.RequestAbortedException>()),
    );
    await sent.future;
    cancelled.complete();
    await failure;
  });
}
