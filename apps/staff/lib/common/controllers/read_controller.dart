import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/staff_session.dart';

import 'latest_read.dart';

enum RefreshState { idle, loading, failed }

/// Each instance is scoped to a particular workspace and query or record.
abstract class ReadController<T extends Object> extends LevitController
    with LevitTasksMixin {
  ReadController(this.session, this.work);
  final StaffSession session;
  final Workspace work;
  bool get current =>
      !isClosed && scope?.isClosing != true && session.work == work;
  final _state = LxVar<LxStatus<T>>(LxWaiting(), isSensitive: true);
  late final state = _state.asReadable;
  int? get _status => switch (_state.value) {
    LxError<T>(error: ApiError(:final status)) => status,
    _ => null,
  };
  bool get denied => _status == 403;
  bool get missing => _status == 404;
  Future<void> retry() => denied ? session.restore() : refresh();
  bool get canLoad => true;

  // Opt in only when the previously published data still describes this read.
  @protected
  bool get retainOnRefresh => false;
  final _refresh = LxVar(RefreshState.idle);
  bool get refreshing => _refresh.value == RefreshState.loading;
  bool get retainedRefreshFailed => _refresh.value == RefreshState.failed;

  @override
  void onInit() {
    super.onInit();
    if (canLoad) unawaited(refresh());
  }

  T? get data => switch (_state.value) {
    LxSuccess<T>(:final value) => value,
    _ => null,
  };

  @protected
  void publish(T value) => _state.value = LxSuccess(value);

  @protected
  Future<T> read(LevitTaskContext task);

  /// Reads have their own engine. A running write reads its page again, and an
  /// engine refuses work submitted by one of its own running tasks.
  @protected
  LevitTaskEngine get reads => _reads ??= own<LevitTaskEngine>(
    LevitTaskEngine(maxConcurrent: maxConcurrentTasks, ownerPath: ownerPath),
  );
  LevitTaskEngine? _reads;

  @override
  FutureOr<void> onBeforeClose() {
    // A write may be waiting for a read. Stop the reads before it is drained.
    _reads?.cancelAll();
    return super.onBeforeClose();
  }

  // The engine handles overlapping runs. The revision also covers a refresh
  // started after a task settled but before its awaiting caller resumed.
  int _revision = 0;

  Future<void> refresh() async {
    if (!current || !canLoad) return;
    final revision = ++_revision;
    bool valid() => revision == _revision && current && canLoad;
    final retain = data != null && retainOnRefresh;
    Levit.batch(() {
      _refresh.value = retain ? RefreshState.loading : RefreshState.idle;
      if (!retain) _state.value = LxWaiting();
    });
    if (!valid()) return;
    try {
      final value = await reads.latestRead<T>('load', read);
      if (value != null && valid()) publish(value);
    } catch (error, stack) {
      if (!valid()) return;
      if (error is ApiError && error.status == 401) {
        _state.value = LxWaiting();
        unawaited(session.restore());
        return;
      }
      if (retain && error is ApiError && error.status >= 500) {
        _refresh.value = RefreshState.failed;
      } else {
        _state.value = LxError(error, stack);
      }
    } finally {
      if (valid() && refreshing) _refresh.value = RefreshState.idle;
    }
  }
}
