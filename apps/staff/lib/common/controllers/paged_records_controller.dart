import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'read_controller.dart';

typedef RecordPage = ({List<Json> items, int? next, int? total});

enum Continuation { idle, loading, failed }

/// Offset is the number consumed by the server, independent of row deduplication.
/// Ignore a continuation that finishes after filters or workspace have changed.
abstract class PagedRecordsController extends ReadController<RecordPage> {
  PagedRecordsController(super.session, super.work);
  bool get active;
  Future<RecordPage> fetchPage(int offset);
  final _more = LxVar(Continuation.idle);
  Continuation get more => _more.value;
  int _revision = 0;

  @override
  Future<RecordPage> read() {
    _revision++;
    _more.value = Continuation.idle;
    return fetchPage(0);
  }

  Future<void> loadMore() async {
    final previous = data;
    final offset = previous?.next;
    if (!active ||
        previous == null ||
        offset == null ||
        more == Continuation.loading) {
      return;
    }
    final version = _revision;
    _more.value = Continuation.loading;
    await runLatestOrNull<void>('next', (task) async {
      bool valid() => active && !task.isCancelled && version == _revision;
      try {
        final page = await fetchPage(offset);
        if (!valid()) return;
        final ids = previous.items.map((item) => item['id']).toSet();
        publish((
          items: [
            ...previous.items,
            ...page.items.where((r) => ids.add(r['id'])),
          ],
          next: page.next,
          total: page.total ?? previous.total,
        ));
        _more.value = Continuation.idle;
      } catch (error) {
        if (!valid()) return;
        if (error is ApiError && (error.status == 401 || error.status == 403)) {
          unawaited(session.restore());
        }
        _more.value = Continuation.failed;
      }
    }, metadata: privateTask);
  }
}
