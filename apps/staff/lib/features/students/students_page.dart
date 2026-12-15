import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:edaya_staff/features/students/students_controller.dart';
import 'package:edaya_staff/features/guardians/guardian_profile_page.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_web_design/edaya.dart';
import 'student_registration.dart';
import 'subject_selection_page.dart';
import 'profile/student_profile_page.dart';
import 'roster_controls.dart';

class StudentsPage extends DirectoryPage<StudentsController> {
  const StudentsPage({super.key});
  @override
  Widget? foreground(StudentsController controller) =>
      controller.subjectSelection
      ? const SubjectSelectionPage()
      : controller.creating
      ? const StudentRegistration()
      : controller.profileKind == Destination.guardians &&
            controller.selected != null
      ? GuardianProfilePage(controller.selected!)
      : controller.selected != null
      ? StudentProfilePage(controller.selected!)
      : null;

  @override
  Widget directory(StudentsController controller) => DirectoryList(
    primary: const _StudentActions(),
    controls: const _StudentControls(),
    actions: (row) => _StudentRow(row),
  );
  @override
  StudentsController createController(AppShellController shell) =>
      StudentsController(shell);
}

class _StudentActions extends LView<StudentsController> {
  const _StudentActions();
  @override
  Widget buildView(BuildContext context, StudentsController controller) =>
      DeskGroup([
        if (controller.canCreate)
          FilledButton.icon(
            onPressed: controller.create,
            icon: const Icon(Icons.person_add_alt_1_outlined, size: Desk.icon),
            label: Text(context.t('Ajouter un élève', 'Add student')),
          ),
        const DirectoryActionsMenu(),
      ]);
}

class _StudentControls extends LView<StudentsController> {
  const _StudentControls();
  @override
  Widget buildView(BuildContext context, StudentsController controller) {
    final c = controller;
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.classId != null) RosterControls(key: ValueKey(c.query.address())),
        if (c.showingList)
          DeskGroup([
            Text(t('Colonnes par ligne', 'Cards per row')),
            DropdownButton<int>(
              value: c.cardColumns,
              onChanged: (n) => c.changeCardColumns(n!),
              items: [
                for (int i = 1; i <= 5; i++)
                  DropdownMenuItem(value: i, child: Text('$i')),
              ],
            ),
          ]),
        const DirectoryActionsBar(),
        if (c.selecting && c.work.can('ENROLLMENT_MANAGE'))
          DeskGroup([
            OutlinedButton(
              onPressed: c.selectedClass == null ? null : c.chooseSubjects,
              child: Text(t('Matières optionnelles', 'Optional subjects')),
            ),
            if (c.selectedClass == null)
              Text(
                t(
                  'Sélectionnez des élèves d’une même classe.',
                  'Select students from one class.',
                ),
              ),
          ]),
      ],
    );
  }
}

class _StudentRow extends LView<StudentsController> {
  const _StudentRow(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, StudentsController controller) {
    final t = context.t;
    return Focus(
      focusNode: controller.rowAnchor(row['id']),
      skipTraversal: true,
      child: PopupMenuButton<String>(
        tooltip: t('Actions pour ${name(row)}', 'Actions for ${name(row)}'),
        onSelected: (action) => controller.rowAction(row, action),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'view',
            child: Text(t('Voir le profil', 'View profile')),
          ),
          if (controller.allows(row, 'STUDENT_MANAGE'))
            PopupMenuItem(
              value: 'edit-profile',
              child: Text(t('Modifier le profil', 'Edit profile')),
            ),
          if (controller.allows(row, 'ENROLLMENT_MANAGE'))
            PopupMenuItem(
              value: 'change-class',
              child: Text(t('Changer de classe', 'Change class')),
            ),
        ],
      ),
    );
  }
}
