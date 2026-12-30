import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';

/// Staff queries return non-null values so only cancellation maps to null.
/// A transport can fail as it aborts. Treat that failure as cancellation
/// before the task engine records it as a teardown failure.
extension StaffReads on LevitTasksMixin {
  Future<T?> latestRead<T extends Object>(
    String id,
    Future<T> Function(LevitTaskContext task) fetch,
  ) => runLatestOrNull<T>(id, _settled(fetch), metadata: privateTask);
}

extension StaffReadEngine on LevitTaskEngine {
  /// [StaffReads.latestRead] on an engine that is separate from the writes.
  Future<T?> latestRead<T extends Object>(
    String id,
    Future<T> Function(LevitTaskContext task) fetch,
  ) async {
    try {
      return await schedule<T>(
        _settled(fetch),
        id: id,
        conflictPolicy: LevitTaskPolicy.restart,
        metadata: privateTask,
      );
    } on LevitTaskCancelledException {
      return null;
    }
  }
}

Future<T> Function(LevitTaskContext task) _settled<T extends Object>(
  Future<T> Function(LevitTaskContext task) fetch,
) => (task) async {
  try {
    final value = await fetch(task);
    task.throwIfCancelled();
    return value;
  } on Exception {
    task.throwIfCancelled();
    rethrow;
  }
};
