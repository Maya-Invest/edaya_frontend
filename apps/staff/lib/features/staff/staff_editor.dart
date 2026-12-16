import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'staff_controller.dart';
import 'staff_editor_controller.dart';
import 'staff_profile_controller.dart';
import 'staff_records.dart';
import 'staff_scope_picker.dart';

class StaffEditor extends LScopedView<StaffEditorController> {
  const StaffEditor({super.key, this.profile, this.deleting = false});
  final StaffProfileController? profile;
  final bool deleting;
  @override
  List<Object?> get args => [profile, deleting];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<StaffEditorController>(
    () =>
        StaffEditorController(scope.find<StaffController>(), profile, deleting),
  );
  @override
  Widget buildView(BuildContext context, StaffEditorController controller) {
    final c = controller;
    final t = context.t;
    final busy = c.busy;
    final labels = context.labels;
    final policy = c.policy;
    final selected = c.selected;
    final errors = c.errors;
    final saved = c.registered;
    final role = c.role;
    final roles = c.roles;
    final title = deleting
        ? t('Supprimer ce membre ?', 'Delete staff member?')
        : saved
        ? t('Membre créé', 'Staff member created')
        : c.creating
        ? t('Ajouter un membre', 'Add staff member')
        : t('Modifier le membre', 'Edit staff member');
    Widget field(String key) => TextField(
      autofocus: key == 'firstName',
      controller: c.fields[key],
      readOnly: busy,
      keyboardType: switch (key) {
        'email' => TextInputType.emailAddress,
        'phone' => TextInputType.phone,
        _ => TextInputType.text,
      },
      maxLength: key == 'identifier' ? 20 : null,
      onChanged: (_) => c.changed(key),
      decoration: InputDecoration(
        labelText: labels.staffField(key),
        errorMaxLines: 3,
        errorText: !errors.contains(key)
            ? null
            : switch (key) {
                'email' => t(
                  'Vérifiez le courriel.',
                  'Check the email address.',
                ),
                'identifier' => t(
                  'Utilisez des lettres, chiffres ou tirets internes.',
                  'Use letters, numbers and internal hyphens.',
                ),
                _ => t('Champ obligatoire.', 'This field is required.'),
              },
      ),
    );
    Widget pair(String left, String right) => LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= Desk.phone &&
            MediaQuery.textScalerOf(context).scale(14) <= 16;
        final width = wide ? (box.maxWidth - Desk.inset) / 2 : box.maxWidth;
        return Wrap(
          spacing: Desk.inset,
          runSpacing: Desk.inset,
          children: [
            for (final key in [left, right])
              SizedBox(width: width, child: field(key)),
          ],
        );
      },
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: StaffScrollPage(
        child: DeskPage(
          title: title,
          reading: true,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (deleting)
                Text(
                  t(
                    'La fiche de ${name(c.original)} sera définitivement supprimée.',
                    'This will permanently delete ${name(c.original)}’s record.',
                  ),
                )
              else if (saved)
                Text(
                  busy
                      ? t(
                          'Attribution de ${selected?.name}…',
                          'Applying ${selected?.name}…',
                        )
                      : t(
                          'Le profil ${selected?.name} n’a pas été attribué. Vérifiez les périmètres avant de réessayer.',
                          'Could not apply ${selected?.name}. Check the scopes before retrying.',
                        ),
                )
              else ...[
                if (c.creating)
                  Text(
                    t(
                      'Ce compte donne accès à l’espace du personnel. Les enseignants ont leur propre annuaire.',
                      'This account is for the staff workspace. Teachers have a separate directory.',
                    ),
                  ),
                pair('firstName', 'lastName'),
                field('identifier'),
                if (!c.loading)
                  DropdownButtonFormField<String>(
                    key: ValueKey(roles.join('|')),
                    isExpanded: true,
                    initialValue: role,
                    decoration: InputDecoration(
                      labelText: labels.staffField('role'),
                    ),
                    items: [
                      for (final item in roles)
                        DropdownMenuItem(
                          value: item,
                          child: Text(
                            labels.roleName(item) ?? item,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: busy ? null : c.setRole,
                  ),
                pair('email', 'phone'),
                if (c.creating)
                  CheckboxListTile(
                    value: c.invite,
                    onChanged: busy ? null : (_) => c.toggleInvite(),
                    title: Text(
                      t('Envoyer une invitation', 'Send account invitation'),
                    ),
                    subtitle: Text(
                      t(
                        'Si un courriel est renseigné.',
                        'When an email address is provided.',
                      ),
                    ),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                if (c.loading)
                  const LinearProgressIndicator()
                else if (c.catalogIssue)
                  DeskGroup([
                    Text(t('Catalogue indisponible.', 'Catalog unavailable.')),
                    TextButton(
                      onPressed: c.load,
                      child: Text(t('Réessayer', 'Retry')),
                    ),
                  ])
                else if (c.canAssign && c.profiles.isNotEmpty)
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selected?.id ?? '',
                    decoration: InputDecoration(
                      labelText: t(
                        'Profil de permissions',
                        'Permission profile',
                      ),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text(t('Aucun', 'None')),
                      ),
                      for (final p in c.profiles)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: busy
                        ? null
                        : (value) => c.assign(value == '' ? null : value),
                  ),
              ],
              if (selected != null && policy.grains.isNotEmpty) ...[
                CheckboxListTile(
                  value: c.defaults,
                  onChanged: busy ? null : (_) => c.toggleDefaults(),
                  title: Text(
                    t(
                      'Inclure les périmètres par défaut',
                      'Include default scopes',
                    ),
                  ),
                  subtitle: Text(
                    t(
                      'Les sélections ci-dessous s’ajoutent aux ressources par défaut.',
                      'The selections below add to the default resources.',
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                IgnorePointer(
                  key: ValueKey(selected.id),
                  ignoring: busy,
                  child: StaffScopePicker(
                    policy: policy,
                    values: c.scopes,
                    onChanged: c.setScopes,
                  ),
                ),
              ],
              if (c.failure case final status? when !saved || status == 403)
                Semantics(
                  liveRegion: true,
                  child: Text(switch (status) {
                    403 => t('Accès refusé.', 'Access denied.'),
                    409 when deleting => t(
                      'Des données sont encore liées à ce membre.',
                      'Other records still reference this member.',
                    ),
                    409 => t(
                      'Vérifiez l’identifiant et le profil.',
                      'Check the identifier and profile.',
                    ),
                    400 || 422 => t(
                      'Vérifiez les champs et les périmètres sélectionnés.',
                      'Check the fields and selected scopes.',
                    ),
                    _ => t(
                      'Échec de la demande. Réessayez.',
                      'Request failed. Try again.',
                    ),
                  }, style: TextStyle(color: context.colors.error)),
                ),
              if (busy) const LinearProgressIndicator(),
              DeskGroup([
                TextButton(
                  autofocus: deleting,
                  onPressed: busy ? null : c.cancel,
                  child: Text(
                    saved
                        ? t('Ouvrir la fiche', 'Open record')
                        : t('Annuler', 'Cancel'),
                  ),
                ),
                FilledButton(
                  onPressed: busy || c.loading ? null : c.submit,
                  style: deleting
                      ? FilledButton.styleFrom(
                          backgroundColor: context.colors.error,
                          foregroundColor: context.colors.onError,
                        )
                      : null,
                  child: Text(
                    deleting
                        ? t('Supprimer', 'Delete')
                        : saved
                        ? t('Réessayer l’attribution', 'Retry assignment')
                        : t('Enregistrer', 'Save'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
