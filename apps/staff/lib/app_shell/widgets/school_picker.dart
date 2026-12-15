import 'package:flutter/material.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/app_shell/widgets/school_picker_controller.dart';

class SchoolPicker extends LScopedView<SchoolPickerController> {
  const SchoolPicker({super.key});

  static Future<SchoolSelection?> show(BuildContext context) async {
    // A Levit dialog borrows the workspace scope until its overlay is removed.
    // Navigator.pop returns the choice before the exit transition finishes.
    Future<SchoolSelection?>? dismissed;
    final choice = await showLevitDialog<SchoolSelection>(
      context: context,
      builder: (dialogContext) {
        dismissed = ModalRoute.of<SchoolSelection>(dialogContext)!.completed;
        return const SchoolPicker();
      },
    );
    await dismissed;
    return choice;
  }

  @override
  void onConfigureScope(LevitScope scope) {
    final shell = scope.find<AppShellController>();
    scope.put<SchoolPickerController>(
      () => SchoolPickerController(shell.session, shell.work),
    );
  }

  @override
  Widget buildView(BuildContext context, SchoolPickerController controller) {
    final work = controller.active;
    final data = context.levit.find<ShellDataController>();
    final state = controller.years;
    final options = controller.options;
    final selection = controller.selection;
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      scrollable: true,
      title: Text(context.t('Établissement et année', 'School and year')),
      content: SizedBox(
        width: 448,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (work.members.length == 1)
              Text(
                data.labelFor(controller.member),
                style: context.type.titleSmall,
              )
            else
              DropdownButtonFormField<Membership>(
                isExpanded: true,
                initialValue: controller.member,
                decoration: InputDecoration(
                  labelText: context.t('Établissement', 'School'),
                ),
                items: [
                  for (final member in work.members)
                    DropdownMenuItem(
                      value: member,
                      child: Text(
                        data.labelFor(member),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: controller.selectMember,
              ),
            if (state is LxError)
              TextButton(
                onPressed: () => controller.preview(controller.member),
                child: Text(context.t('Réessayer', 'Retry')),
              )
            else if (options == null)
              const LinearProgressIndicator()
            else if (options.isEmpty)
              Text(context.t('Aucune année scolaire', 'No academic years'))
            else
              RadioGroup<String>(
                groupValue: controller.year,
                onChanged: controller.chooseYear,
                child: Column(
                  children: [
                    for (final y in options)
                      RadioListTile<String>(
                        value: y['id'],
                        title: Text(y['name']),
                        subtitle: Text(
                          "${(y['startDate'] as String).split('T').first} – ${(y['endDate'] as String).split('T').first} · ${context.status(y['status'])}",
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Annuler', 'Cancel')),
        ),
        FilledButton(
          onPressed: selection != null
              ? () => Navigator.pop(context, selection)
              : null,
          child: Text(context.t('Appliquer', 'Apply')),
        ),
      ],
    );
  }
}
