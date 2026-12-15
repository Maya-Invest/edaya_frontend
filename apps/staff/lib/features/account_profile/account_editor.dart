import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'account_profile_service.dart';

typedef ConfirmDiscard = Future<bool> Function(BuildContext);

abstract class AccountEditor extends LevitController with LevitTasksMixin {
  AccountEditor(
    this.work,
    this.session,
    this.router,
    this.shell,
    this._discard,
  );
  final Workspace work;
  final StaffSession session;
  final StaffRouter router;
  final ShellDataController? shell;
  final ConfirmDiscard _discard;
  late final api = AccountProfileService(work, session.auth, () => current);
  bool get current =>
      !isClosed &&
      !isClosing &&
      scope?.isClosing != true &&
      identical(session.work, work) &&
      session.account?.id == work.account.id;
  bool get dirty;
  bool get saving;

  @override
  void onInit() {
    super.onInit();
    own(router.guardExit(_checkExit));
  }

  Future<bool> _checkExit(Uri next) async {
    if (!current || next == router.address) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    if (context == null) return false;
    return await _discard(context) && current && !saving;
  }

  /// Share the shell's in-flight own-profile request on direct URL entry.
  void whenProfileAvailable(VoidCallback load) {
    final parent = shell;
    if (parent == null || !parent.profileLoading) {
      load();
      return;
    }
    var pending = true;
    LxWorker.onChangeDistinct(lxComputed(() => parent.profileLoading), (
      loading,
    ) {
      if (!loading && pending && current) {
        pending = false;
        load();
      }
    });
  }

  Future<void> refreshShell() async {
    if (!current) return;
    try {
      await shell?.refreshProfile();
    } on Object {
      // A shell refresh failure must not replay a confirmed mutation.
    }
  }
}
