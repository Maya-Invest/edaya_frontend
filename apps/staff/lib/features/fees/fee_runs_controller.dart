import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'fee.dart';
import 'fees_controller.dart';

class FeeRunsController extends ReadController<List<Json>> with LevitTimeMixin {
  FeeRunsController(this.page, this.fee) : super(page.session, page.work);
  final FeesController page;
  final Fee fee;
  final _options = LxVar<BillingOptions?>(null, isSensitive: true);
  final _busy = LxVar(false);
  final _failed = LxVar(false);
  final _requests = <String, String>{};
  bool get active => current && page.item == fee;
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get canRetry =>
      page.service.canAutomate && _options.value?.allowed == true;
  String? get retryId {
    if (!page.retrying || !canRetry) return null;
    final row = data
        ?.where(
          (r) =>
              r['id'] == page.uri.queryParameters['modalTarget'] &&
              r['status'] == 'failed',
        )
        .firstOrNull;
    return row?['id'];
  }

  String? criteria(bool grade) {
    final ids =
        fee.automatic[grade ? 'gradeLevelIds' : 'placementStatusIds'] as List?;
    final options = grade ? _options.value?.grades : _options.value?.placements;
    return ids?.map((id) => options?[id] ?? id).join(', ');
  }

  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final options = await page.service.options();
    final runs = await page.service.runs(fee.id);
    task.throwIfCancelled();
    if (active) {
      _options.value = options;
      _schedule();
    }
    return runs;
  }

  void _schedule() {
    debounce('watch', const Duration(seconds: 3), () => unawaited(_watch()));
  }

  Future<void> _watch() async {
    if (!active || busy) return;
    try {
      final rows = await page.service.runs(fee.id);
      if (!active || busy) return;
      final prior = data;
      if (prior == null ||
          rows.length != prior.length ||
          rows.indexed.any(
            (v) => [
              'id',
              'status',
              'createdCount',
              'skippedCount',
            ].any((k) => prior[v.$1][k] != v.$2[k]),
          )) {
        publish(rows);
        page.changed();
      }
    } on ApiError catch (e) {
      if (e.status == 403 || e.status == 401) {
        if (active) await refresh();
        return;
      }
    } catch (_) {
      /* Keep the last server snapshot until the next scheduled read. */
    }
    if (active && !busy) _schedule();
  }

  void request(String id) {
    if (active && canRetry && !busy) {
      _failed.value = false;
      page.startRetry(id);
    }
  }

  Future<void> confirm() async {
    final id = retryId;
    if (!active || busy || id == null) return;
    await runJoin<void>('retry-run', (task) async {
      _busy.value = true;
      _failed.value = false;
      cancelTimer('watch');
      try {
        await page.service.retryBilling(id, _requests.putIfAbsent(id, newUuid));
        if (!active || task.isCancelled) return;
        _requests.remove(id);
        if (page.retrying && retryId == id) page.close();
        publish([
          for (final r in data ?? <Json>[])
            if (r['id'] == id) {...r, 'status': 'pending'} else r,
        ]);
        page.changed();
      } catch (_) {
        if (active) _failed.value = true;
      } finally {
        if (active) {
          _busy.value = false;
          _schedule();
        }
      }
    }, metadata: privateTask);
  }
}
