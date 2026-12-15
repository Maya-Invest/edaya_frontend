import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_page.dart';
import 'teacher_editor.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'teachers_controller.dart';

class TeachersPage extends DirectoryPage<TeachersController> {
  const TeachersPage({super.key});
  @override
  TeachersController createController(AppShellController shell) =>
      TeachersController(shell);
  @override
  Widget? foreground(TeachersController controller) => controller.creating
      ? const TeacherEditor()
      : controller.selected == null
      ? null
      : TeacherProfilePage(controller.selected!);
  @override
  Widget directory(TeachersController controller) => DirectoryList(
    primary: const _Actions(),
    controls: const DirectoryActionsBar(),
    actions: (row) => _TeacherRow(row),
  );
}

class _Actions extends LView<TeachersController> {
  const _Actions();
  @override
  Widget buildView(BuildContext context, TeachersController controller) =>
      DeskGroup([
        if (controller.manage)
          FilledButton.icon(
            onPressed: controller.create,
            icon: const Icon(Icons.add),
            label: Text(context.t('Ajouter un enseignant', 'Add teacher')),
          ),
        const DirectoryActionsMenu(),
      ]);
}

class _TeacherRow extends LView<TeachersController> {
  const _TeacherRow(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, TeachersController controller) {
    final t = context.t;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: t('Voir ${name(row)}', 'View ${name(row)}'),
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => controller.open(row),
        ),
        if (controller.manage)
          PopupMenuButton<String>(
            tooltip: t('Actions pour ${name(row)}', 'Actions for ${name(row)}'),
            onSelected: (mode) => controller.rowAction(row, mode),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit-profile',
                child: Text(t('Modifier le profil', 'Edit profile')),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text(t('Supprimer', 'Delete')),
              ),
            ],
          ),
      ],
    );
  }
}
