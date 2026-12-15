import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_api_client/edaya_api_client.dart';

abstract interface class TeacherFormHost {
  StaffRouter get formRouter;
  bool get permitted;
  void dismiss();
  void saved();
}

/// Navigation protection shared by each inline tab editor.
mixin TeacherForm on LevitController {
  TeacherFormHost get profile;
  bool get dirty;
  final _saving = LxVar(false);
  final _failure = LxVar<int?>(null);
  bool get saving => _saving.value;
  int? get failure => _failure.value;
  bool _committed = false;
  late final _uri = profile.formRouter.address;
  bool get active =>
      !isClosed &&
      !isClosing &&
      profile.permitted &&
      profile.formRouter.address == _uri;
  @override
  void onInit() {
    super.onInit();
    final router = profile.formRouter;
    final uri = _uri;
    own(
      router.guardExit((next) async {
        if (!active || _committed || next == uri) return true;
        if (saving) return false;
        if (!dirty) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !saving;
      }),
    );
  }

  Future<void> commit(Future<void> Function() action) async {
    if (!active || saving || _committed) return;
    _saving.value = true;
    _failure.value = null;
    try {
      await action();
      if (!active) return;
      _committed = true;
      profile.saved();
    } catch (error) {
      if (active) _failure.value = error is ApiError ? error.status : 0;
    } finally {
      if (active) _saving.value = false;
    }
  }

  void cancel() {
    if (active && !saving) profile.dismiss();
  }
}
