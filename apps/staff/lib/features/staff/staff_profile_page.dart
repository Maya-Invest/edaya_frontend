import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/profile/account_invitations.dart';
import 'package:edaya_staff/common/profile/person_portrait.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'staff_controller.dart';
import 'staff_editor.dart';
import 'staff_profile_controller.dart';
import 'staff_records.dart';
import 'permissions/staff_permissions.dart';

class StaffProfilePage extends LScopedView<StaffProfileController> {
  const StaffProfilePage(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<StaffProfileController>(
    () => StaffProfileController(scope.find<StaffController>(), id),
  );
  @override
  Widget buildView(BuildContext context, StaffProfileController controller) {
    final c = controller;
    final t = context.t;
    final labels = context.labels;
    final close = c.page.closeProfile;
    return StaffLayers(
      dialog: c.editing || c.deleting
          ? StaffEditor(profile: c, deleting: c.deleting)
          : null,
      wide: c.editing,
      onCancel: c.page.dismiss,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
        child: FocusScope(
          autofocus: true,
          child: StaffScrollPage(
            key: ValueKey((id, c.page.permissions)),
            child: DeskPage(
              title: c.displayName.isEmpty
                  ? t('Fiche du personnel', 'Staff profile')
                  : c.displayName,
              reading: true,
              primary: DeskGroup([
                if (c.page.permissions)
                  TextButton(
                    onPressed: c.showProfile,
                    child: Text(t('Profil', 'Profile')),
                  )
                else if (c.page.audit && c.work.yearId != null)
                  TextButton(
                    onPressed: c.showPermissions,
                    child: Text(t('Autorisations', 'Permissions')),
                  ),
                if (c.manage && !c.page.permissions)
                  OutlinedButton(
                    onPressed: c.busy ? null : c.edit,
                    child: Text(t('Modifier', 'Edit')),
                  ),
                IconButton(
                  focusNode: c.closeFocus,
                  onPressed: close,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                ),
              ]),
              body: result(
                context,
                c,
                (person) => c.page.permissions
                    ? const StaffPermissions()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Desk.inset,
                        children: [
                          PersonPortrait(
                            kind: 'staff',
                            person: person,
                            permission: 'STAFF_MANAGE',
                            onSaved: c.photo,
                          ),
                          SelectionArea(
                            child: LayoutBuilder(
                              builder: (context, box) {
                                final half =
                                    box.maxWidth >= Desk.phone &&
                                    MediaQuery.textScalerOf(
                                          context,
                                        ).scale(14) <=
                                        16;
                                return Wrap(
                                  spacing: Desk.inset,
                                  runSpacing: Desk.inset,
                                  children: [
                                    for (final key in [
                                      'role',
                                      'department',
                                      'identifier',
                                      'email',
                                      'phone',
                                      'classes',
                                      'subjects',
                                    ])
                                      if (labels.staffValue(person, key) != '—')
                                        SizedBox(
                                          width: half
                                              ? (box.maxWidth - Desk.inset) / 2
                                              : box.maxWidth,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                labels.staffField(key),
                                                style: context.type.bodySmall
                                                    ?.copyWith(
                                                      color: context
                                                          .colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                              Text(
                                                labels.staffValue(person, key),
                                              ),
                                            ],
                                          ),
                                        ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const Divider(),
                          if (c.canChangeStatus)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              value: person['isActive'] == true,
                              onChanged: c.busy ? null : c.status,
                              title: Text(t('Compte actif', 'Active account')),
                              subtitle: Text(
                                t(
                                  'Un membre inactif ne peut pas se connecter.',
                                  'Inactive members cannot sign in.',
                                ),
                              ),
                            )
                          else
                            Text(labels.staffValue(person, 'isActive')),
                          if (c.failure != null)
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                t(
                                  'Le statut précédent a été rétabli. Réessayez.',
                                  'The previous status was restored. Try again.',
                                ),
                                style: TextStyle(color: context.colors.error),
                              ),
                            ),
                          AccountInvitations(kind: 'staff', person: person),
                          if (c.canRemove)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: context.colors.error,
                                ),
                                onPressed: c.busy ? null : c.remove,
                                child: Text(
                                  t(
                                    'Supprimer le membre',
                                    'Delete staff member',
                                  ),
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
