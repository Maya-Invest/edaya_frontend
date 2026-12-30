import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'latest_read.dart';
import 'read_controller.dart';

typedef RecordPage = ({List<Json> items, int? next, int? total});

enum Continuation { idle, loading, failed }

/// The initial query and its continuation use different task IDs. A refresh
/// cancels both the previous load (via restart) and any pending continuation.
abstract class PagedReadController<T extends Object> extends ReadController<T> {
  PagedReadController(super.session, super.work);

  bool get canAppend;
  Future<T> fetchPage(int offset, LevitTaskContext task);
  int? nextOffset(T previous);
  T mergePage(T previous, T next);

  final _more = LxVar(Continuation.idle);
  Continuation get more => _more.value;

  @override
  Future<T> read(LevitTaskContext task) => fetchPage(0, task);

  @override
  Future<void> refresh() {
    if (!current || !canLoad) return Future.value();
    reads.cancel('append');
    _more.value = Continuation.idle;
    return super.refresh();
  }

  Future<void> loadMore() async {
    if (!current || !canAppend || more == Continuation.loading) return;
    final previous = data;
    if (previous == null) return;
    final offset = nextOffset(previous);
    if (offset == null) return;
    final source = state.value;
    bool valid() => current && canAppend && identical(state.value, source);
    _more.value = Continuation.loading;
    try {
      final next = await reads.latestRead<T>(
        'append',
        (task) => fetchPage(offset, task),
      );
      if (next == null || !valid()) return;
      final merged = mergePage(previous, next);
      Levit.batch(() {
        publish(merged);
        _more.value = Continuation.idle;
      });
    } catch (error) {
      if (!valid()) return;
      _more.value = Continuation.failed;
      if (error is ApiError && (error.status == 401 || error.status == 403)) {
        unawaited(session.restore());
      }
    }
  }
}

abstract class PagedRecordsController extends PagedReadController<RecordPage> {
  PagedRecordsController(super.session, super.work);
  bool get active;
  @override
  bool get canAppend => active;
  @override
  int? nextOffset(RecordPage previous) => previous.next;

  @override
  RecordPage mergePage(RecordPage previous, RecordPage next) {
    final ids = previous.items.map((item) => item['id']).toSet();
    return (
      items: [...previous.items, ...next.items.where((r) => ids.add(r['id']))],
      next: next.next,
      total: next.total ?? previous.total,
    );
  }
}
