import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/account_invitations.dart';
import 'package:edaya_staff/common/profile/person_portrait.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'guardian_fields.dart';
import 'guardian_editor.dart';
import 'guardian_profile_controller.dart';
import 'guardian_relationship.dart';

class GuardianProfilePage extends LScopedView<GuardianProfileController> {
  const GuardianProfilePage(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<GuardianProfileController>(
        () => GuardianProfileController(scope.find<DirectoryController>(), id),
      );
  @override
  Widget buildView(BuildContext context, GuardianProfileController controller) {
    final c = controller;
    final t = context.t;
    final label = context.labels.guardianField;
    final value = context.labels.guardianValue;
    Widget? editor;
    if (c.data != null) {
      if (c.action == 'edit-profile' || c.action == 'delete') {
        editor = GuardianEditor(profile: c, deleting: c.action == 'delete');
      }
      if (c.action == 'guardian-relationship' &&
          (c.targetedLink != null || c.canLink && c.target == 'new')) {
        editor = GuardianRelationship(c.targetedLink);
      }
    }
    final preferred = c.preferred;
    Widget facts(Json row, List<String> keys) => LayoutBuilder(
      builder: (context, box) {
        final half =
            box.maxWidth > Desk.phone &&
            MediaQuery.textScalerOf(context).scale(14) <= 16;
        return Wrap(
          spacing: Desk.inset,
          runSpacing: Desk.inset,
          children: [
            for (final key in keys)
              if (row[key] != null && row[key] != '')
                SizedBox(
                  width: half ? (box.maxWidth - Desk.inset) / 2 : box.maxWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        key == preferred &&
                                row['phone'] != null &&
                                row['email'] != null
                            ? '${label(key)} · ${t('préféré', 'preferred')}'
                            : label(key),
                        style: context.type.bodySmall?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      Text(value(row, key)),
                    ],
                  ),
                ),
          ],
        );
      },
    );
    return StaffLayers(
      dialog: editor,
      wide: c.action == 'edit-profile',
      onCancel: c.dismiss,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
        child: FocusScope(
          autofocus: true,
          child: StaffScrollPage(
            child: DeskPage(
              reading: true,
              title: c.displayName.isEmpty
                  ? t('Responsable', 'Guardian')
                  : c.displayName,
              primary: DeskGroup([
                if (c.hasOrigin) BackButton(onPressed: c.back),
                if (c.manage && c.data != null)
                  OutlinedButton(
                    onPressed: () => c.openAction('edit-profile'),
                    child: Text(t('Modifier', 'Edit')),
                  ),
                IconButton(
                  focusNode: c.closeFocus,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: c.close,
                  icon: const Icon(Icons.close),
                ),
              ]),
              body: result(
                context,
                c,
                (row) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.inset,
                  children: [
                    PersonPortrait(
                      kind: 'guardian',
                      person: row,
                      permission: 'PARENT_MANAGE',
                      onSaved: c.photoSaved,
                    ),
                    SelectionArea(
                      child: facts(row, [
                        ...identityFields.skip(2),
                        ...contactFields,
                      ]),
                    ),
                    const Divider(),
                    facts(row, [...notificationFields, 'hasAccess']),
                    AccountInvitations(kind: 'guardian', person: row),
                    const Divider(),
                    DeskCollectionToolbar(
                      heading: t('Élèves liés', 'Linked students'),
                      summary: context.labels.resultCount(c.links.length),
                      primary: c.canLink
                          ? OutlinedButton.icon(
                              onPressed: () => c.openAction(
                                'guardian-relationship',
                                student: 'new',
                              ),
                              icon: const Icon(Icons.add),
                              label: Text(t('Lier un élève', 'Link student')),
                            )
                          : null,
                    ),
                    if (c.links.isEmpty)
                      Text(t('Aucun élève lié.', 'No linked students.')),
                    for (final link in c.links) ...[
                      DeskGroup([
                        if (link['student'] case final Json student) ...[
                          PersonPortrait.related(
                            kind: 'student',
                            person: student,
                            relatedTo: c.id,
                          ),
                          TextButton(
                            focusNode: c.linkFocus(student['id']),
                            onPressed: () => c.openStudent(student),
                            child: Text(name(student)),
                          ),
                          if (c.className(student) case final group?)
                            Text(group),
                        ] else
                          Text(t('Accès limité', 'Restricted')),
                        Text(label(link['relationship'] ?? 'parent')),
                        if (c.manage)
                          TextButton(
                            onPressed: () => c.openAction(
                              'guardian-relationship',
                              student: link['studentId'],
                            ),
                            child: Text(
                              t('Modifier le lien', 'Edit relationship'),
                            ),
                          ),
                      ]),
                      facts(link, [...linkFlags, ...linkDetails]),
                      const Divider(),
                    ],
                    if (c.manage)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => c.openAction('delete'),
                          style: TextButton.styleFrom(
                            foregroundColor: context.colors.error,
                          ),
                          child: Text(
                            t('Supprimer le responsable', 'Delete guardian'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
