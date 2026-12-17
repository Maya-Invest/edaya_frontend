import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/permission_profiles/permission_labels.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_groups_controller.dart';
import 'class_assignments_controller.dart';

class ClassAssignments extends LScopedView<ClassAssignmentsController> {
  const ClassAssignments(this.group, {super.key});
  final ClassGroup group;
  @override
  List<Object?> get args => [group];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<ClassAssignmentsController>(
        () => ClassAssignmentsController(
          scope.find<ClassGroupsController>(),
          group,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    ClassAssignmentsController controller,
  ) {
    final t = context.t,
        c = controller,
        label = PermissionLabels(context.labels.language).action;
    return result(context, c, (data) {
      String summary(Json row) =>
          "${data.staff[row['staffId']] ?? t('Membre indisponible', 'Staff unavailable')} · ${row['responsibility']}";
      final choices = c.choices(label);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (c.editing || c.deleting)
            StaffDialog(
              scroll: true,
              onDismiss: c.cancel,
              child: DeskPanel(
                children: [
                  Text(
                    c.deleting
                        ? t(
                            'Retirer cette affectation ?',
                            'Remove this assignment?',
                          )
                        : data.target == null
                        ? t('Nouvelle affectation', 'New staff assignment')
                        : t('Modifier l’affectation', 'Edit staff assignment'),
                    style: context.type.titleMedium,
                  ),
                  if (c.deleting)
                    Text(summary(data.target!))
                  else ...[
                    if (data.active.length > 8)
                      TextField(
                        controller: c.memberSearch,
                        onChanged: c.filterStaff,
                        decoration: InputDecoration(
                          labelText: t('Rechercher un membre', 'Find staff'),
                        ),
                      ),
                    if (data.active.isEmpty)
                      Text(
                        t(
                          'Aucun membre actif disponible.',
                          'No active staff available.',
                        ),
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: data.active.contains(c.member)
                            ? c.member
                            : null,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: t('Personnel', 'Staff member'),
                          errorText:
                              c.invalid && !data.active.contains(c.member)
                              ? t(
                                  'Choisissez un membre actif.',
                                  'Choose an active member.',
                                )
                              : null,
                        ),
                        items: [
                          for (final item in c.members.entries)
                            DropdownMenuItem(
                              value: item.key,
                              child: Text(
                                item.value,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: c.busy ? null : c.choose,
                      ),
                    TextField(
                      controller: c.responsibility,
                      readOnly: c.busy,
                      decoration: InputDecoration(
                        labelText: t('Responsabilité', 'Responsibility'),
                        errorText:
                            c.invalid && c.responsibility.text.trim().isEmpty
                            ? t(
                                'Indiquez la responsabilité.',
                                'Enter a responsibility.',
                              )
                            : null,
                      ),
                    ),
                    if (data.permissions.isNotEmpty) ...[
                      Text(
                        t(
                          'Permissions de classe · ${c.selected.length}',
                          'Class permissions · ${c.selected.length}',
                        ),
                        style: context.type.titleMedium,
                      ),
                      Text(
                        t(
                          'Les permissions choisies sont liées à cette affectation.',
                          'These permissions apply only through this assignment.',
                        ),
                      ),
                      if (data.permissions.length > 8)
                        TextField(
                          controller: c.search,
                          onChanged: c.filter,
                          decoration: InputDecoration(
                            labelText: t(
                              'Rechercher une permission',
                              'Find a permission',
                            ),
                          ),
                        ),
                      if (choices.isEmpty)
                        Text(
                          t(
                            'Aucune permission correspondante.',
                            'No matching permissions.',
                          ),
                        ),
                      for (final key in choices)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(label(key)),
                          controlAffinity: ListTileControlAffinity.leading,
                          value: c.selected.contains(key),
                          onChanged: c.busy ? null : (_) => c.toggle(key),
                        ),
                    ],
                  ],
                  if (c.failed)
                    Text(
                      t(
                        'Modification impossible. Vérifiez vos droits et réessayez.',
                        'Change failed. Check your permissions and try again.',
                      ),
                      style: TextStyle(color: context.colors.error),
                    ),
                  if (c.busy) const LinearProgressIndicator(),
                  DeskGroup([
                    TextButton(
                      onPressed: c.busy ? null : c.cancel,
                      child: Text(t('Annuler', 'Cancel')),
                    ),
                    if (c.deleting || data.active.isNotEmpty)
                      FilledButton(
                        onPressed: c.busy ? null : c.save,
                        child: Text(
                          c.deleting
                              ? t('Retirer', 'Remove')
                              : t('Enregistrer', 'Save'),
                        ),
                      ),
                  ]),
                ],
              ),
            ),
          ...[
            if (c.refused)
              DeskGroup([
                Text(t('Action indisponible.', 'Action unavailable.')),
                TextButton(
                  onPressed: c.cancel,
                  child: Text(t('Fermer', 'Close')),
                ),
              ]),
            DeskCollectionToolbar(
              summary: context.labels.resultCount(data.records.length),
              primary: c.manage
                  ? FilledButton.icon(
                      onPressed: c.open,
                      icon: const Icon(Icons.add),
                      label: Text(t('Affecter un membre', 'Assign staff')),
                    )
                  : null,
            ),
            if (data.records.isEmpty)
              Text(
                t(
                  'Aucun membre affecté à cette classe.',
                  'No staff assigned to this class.',
                ),
              ),
            for (final row in data.records) ...[
              Text(summary(row), style: context.type.titleMedium),
              if ((row['permissions'] as List? ?? []).isNotEmpty)
                Text(
                  (row['permissions'] as List)
                      .cast<String>()
                      .map(label)
                      .join(' · '),
                ),
              if (c.manage)
                DeskGroup([
                  TextButton(
                    onPressed: () => c.open(row: row),
                    child: Text(
                      t('Modifier l’affectation', 'Edit staff assignment'),
                    ),
                  ),
                  if (c.canRemove(row))
                    IconButton(
                      onPressed: () => c.open(row: row, remove: true),
                      tooltip: t(
                        'Retirer l’affectation',
                        'Remove staff assignment',
                      ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                ]),
              const Divider(),
            ],
          ],
        ],
      );
    });
  }
}
