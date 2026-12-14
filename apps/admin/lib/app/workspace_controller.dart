import 'dart:async';
import 'package:levit_flutter/levit_flutter.dart';
import '../session.dart';
import '../routing/routes.dart';

class AdminWorkspaceController extends LevitController {
  AdminWorkspaceController(this.session, this.user)
    : generation = session.generation;
  final AdminSession session;
  final Operator user;
  final int generation;
  bool get current =>
      !isClosed &&
      !session.isClosed &&
      generation == session.generation &&
      identical(user, session.actor);
}

/// One owner per route and applied list query. Detail selectors are excluded.
abstract class FeatureController extends LevitController with LevitTasksMixin {
  FeatureController(this.workspace, this.location);
  final AdminWorkspaceController workspace;
  final AdminLocation location;
  Map<String, String> get q => location.q;
  String get tab => location.tab;
  Json get paging => location.paging;
  bool can(String permission) => workspace.user.can(permission);
  bool get current => !isClosed && workspace.current;
  final _result = LxVar<LxStatus<Json>>(LxWaiting(), isSensitive: true);
  LxReadable<LxStatus<Json>> get result => _result.asReadable;
  @override
  void onInit() {
    super.onInit();
    unawaited(refresh());
  }

  Future<Json> read(LevitTaskContext task);
  Future<void> refresh() async {
    if (!current) return;
    _result.value = LxWaiting();
    await runLatestOrNull<void>('load', (task) async {
      try {
        final data = await read(task);
        if (current && !task.isCancelled) _result.value = LxSuccess(data);
      } catch (error, stack) {
        if (current && !task.isCancelled) _result.value = LxError(error, stack);
      }
    }, metadata: privateTask);
  }
}
