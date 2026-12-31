import 'package:edaya_shared/edaya_shared.dart' show personalTask;
import 'package:levit_flutter/levit_flutter.dart';

/// Draft writes replace the register at a specific revision. Read that revision
/// inside each queued operation, after the previous save has settled.
class AttendanceDraftQueue extends LevitController with LevitTasksMixin {
  late final _writing = own(LxVar(false));
  LxReadable<bool> get writing => _writing.asReadable;
  Future<void> _tail = Future.value();
  Future<void> get settled => _tail;

  Future<bool> add(
    Future<bool> Function() write, {
    required bool Function() active,
  }) {
    _writing.value = true;
    final result = runQueued<bool>(
      'register',
      (_) => active() ? write() : false,
      metadata: personalTask,
    );
    // A failed operation is reported to its caller; later pupils can still save.
    final tail = _tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result.whenComplete(() {
      if (active() && identical(tail, _tail)) _writing.value = false;
    });
  }
}
