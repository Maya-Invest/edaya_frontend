import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/staff_session.dart';

/// Each instance is scoped to a particular workspace and query or record.
abstract class ReadController<T> extends LevitController with LevitTasksMixin {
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

  Future<T> read();
  Future<void> refresh() async {
    if (!current || !canLoad) return;
    _state.value = LxWaiting();
    await runLatestOrNull<void>('load', (task) async {
      try {
        final value = await read();
        if (current && !task.isCancelled) publish(value);
      } catch (error, stack) {
        if (!current || task.isCancelled) return;
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
          return;
        }
        _state.value = LxError(error, stack);
      }
    }, metadata: privateTask);
  }
}
