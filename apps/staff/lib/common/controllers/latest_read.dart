import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// Staff queries return non-null values so only cancellation maps to null.
/// A transport can fail as it aborts. Treat that failure as cancellation
/// before the task engine records it as a teardown failure.
extension StaffReads on LevitTasksMixin {
  Future<T?> latestRead<T extends Object>(
    String id,
    Future<T> Function(LevitTaskContext task) fetch,
  ) => runLatestOrNull<T>(id, (task) async {
    try {
      final value = await fetch(task);
      task.throwIfCancelled();
      return value;
    } on Exception {
      task.throwIfCancelled();
      rethrow;
    }
  }, metadata: privateTask);
}
