import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'guardian_profile_page.dart';
import 'guardian_editor.dart';
import 'guardians_controller.dart';

class GuardiansPage extends DirectoryPage<GuardiansController> {
  const GuardiansPage({super.key});
  @override
  GuardiansController createController(AppShellController shell) =>
      GuardiansController(shell);
  @override
  Widget? foreground(GuardiansController controller) => controller.creating
      ? const GuardianEditor()
      : controller.selected == null
      ? null
      : GuardianProfilePage(controller.selected!);
  @override
  Widget directory(GuardiansController controller) => DirectoryList(
    primary: controller.manage ? const _Actions() : null,
    controls: controller.showActionsBar ? const DirectoryActionsBar() : null,
  );
}

class _Actions extends LView<GuardiansController> {
  const _Actions();
  @override
  Widget buildView(BuildContext context, GuardiansController controller) =>
      FilledButton.icon(
        onPressed: controller.create,
        icon: const Icon(Icons.add),
        label: Text(context.t('Ajouter un responsable', 'Add guardian')),
      );
}
