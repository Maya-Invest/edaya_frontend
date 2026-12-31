import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

void main() {
  DataStatus of(LxStatus<List<int>> read) =>
      read.dataStatus((rows) => rows.isEmpty);

  test('a read with nothing to show says why', () {
    expect(of(LxIdle()), DataStatus.empty);
    expect(of(LxWaiting()), DataStatus.loading);
    expect(of(const LxError('offline')), DataStatus.error);
    expect(of(const LxSuccess([])), DataStatus.empty);
  });

  test('what is known stays readable while it is read again or fails', () {
    const known = LxSuccess([1]);
    final again = LxWaiting.fromPrevious(known);
    expect(of(known), DataStatus.ready);
    expect(of(again), DataStatus.ready);
    expect(of(LxError.fromPrevious('offline', null, again)), DataStatus.ready);
  });

  test('only a failure has words', () {
    String words(String error) => 'Failed: $error';
    expect(LxWaiting<int>().failure(words), isEmpty);
    expect(const LxSuccess(1).failure(words), isEmpty);
    expect(const LxError<int>('offline').failure(words), 'Failed: offline');
  });
}
