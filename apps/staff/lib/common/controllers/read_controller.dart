import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/staff_session.dart';

import 'latest_read.dart';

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

  // The engine handles overlapping runs. The revision also covers a refresh
  // started after a task settled but before its awaiting caller resumed.
  int _revision = 0;

  Future<void> refresh() async {
    if (!current || !canLoad) return;
    final revision = ++_revision;
    bool valid() => revision == _revision && current && canLoad;
    _state.value = LxWaiting();
    if (!valid()) return;
    try {
      final value = await latestRead<T>('load', read);
      if (value != null && valid()) publish(value);
    } catch (error, stack) {
      if (!valid()) return;
      if (error is ApiError && error.status == 401) {
        unawaited(session.restore());
        return;
      }
      _state.value = LxError(error, stack);
    }
  }
}
