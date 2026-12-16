import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'staff_controller.dart';
import 'staff_editor.dart';
import 'staff_profile_page.dart';

class StaffPage extends DirectoryPage<StaffController> {
  const StaffPage({super.key});
  @override
  StaffController createController(AppShellController shell) =>
      StaffController(shell);
  @override
  Widget? foreground(StaffController controller) {
    final id = controller.selected;
    if (id != null && controller.permissions && !controller.audit) {
      return const _PermissionEntry();
    }
    if (controller.creating) return const StaffEditor();
    return id == null ? null : StaffProfilePage(id);
  }

  @override
  Widget directory(StaffController controller) => DirectoryList(
    primary: controller.manage ? const _Actions() : null,
    controls: controller.showActionsBar ? const DirectoryActionsBar() : null,
  );
}

class _PermissionEntry extends LView<StaffController> {
  const _PermissionEntry();
  @override
  Widget buildView(BuildContext context, StaffController controller) => Center(
    child: DeskGroup([
      Text(context.t('Accès refusé', 'Access denied')),
      TextButton(
        onPressed: controller.backToProfile,
        child: Text(context.t('Profil', 'Profile')),
      ),
    ]),
  );
}

class _Actions extends LView<StaffController> {
  const _Actions();
  @override
  Widget buildView(BuildContext context, StaffController controller) =>
      FilledButton.icon(
        onPressed: controller.create,
        icon: const Icon(Icons.add),
        label: Text(context.t('Ajouter un membre', 'Add staff member')),
      );
}
