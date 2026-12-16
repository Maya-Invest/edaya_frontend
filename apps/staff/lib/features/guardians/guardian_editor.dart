import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'guardian_fields.dart';
import 'guardian_editor_controller.dart';
import 'guardian_profile_controller.dart';

class GuardianEditor extends LScopedView<GuardianEditorController> {
  const GuardianEditor({super.key, this.profile, this.deleting = false});
  final GuardianProfileController? profile;
  final bool deleting;
  @override
  List<Object?> get args => [profile, deleting];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<GuardianEditorController>(
        () => GuardianEditorController(
          scope.find<DirectoryController>(),
          profile,
          deleting,
        ),
      );
  @override
  Widget buildView(BuildContext context, GuardianEditorController controller) {
    final c = controller;
    final t = context.t;
    final label = context.labels.guardianField;
    final busy = c.busy;
    final errors = c.errors;
    final flags = c.flags;
    Widget field(String key) => TextField(
      autofocus: key == 'firstName',
      readOnly: busy,
      maxLength: key == 'identifier' ? 20 : null,
      controller: c.fields[key],
      keyboardType: switch (key) {
        'phone' || 'alternativePhone' => TextInputType.phone,
        'email' => TextInputType.emailAddress,
        _ => TextInputType.text,
      },
      onChanged: (_) => c.changed(key),
      decoration: InputDecoration(
        labelText: label(key),
        errorMaxLines: 4,
        errorText: !errors.contains(key)
            ? null
            : switch (key) {
                'identifier' => t(
                  'Utilisez des lettres, des chiffres et des tirets internes.',
                  'Use letters, numbers and internal hyphens.',
                ),
                'email' => t(
                  'Vérifiez le courriel.',
                  'Check the email address.',
                ),
                _ => t('Nom obligatoire.', 'Last name is required.'),
              },
      ),
    );
    Widget pairs(List<String> keys) => LayoutBuilder(
      builder: (context, box) {
        final half =
            box.maxWidth > Desk.phone &&
            MediaQuery.textScalerOf(context).scale(14) <= 16;
        return Wrap(
          spacing: Desk.inset,
          runSpacing: Desk.inset,
          children: [
            for (final key in keys)
              SizedBox(
                width: half ? (box.maxWidth - Desk.inset) / 2 : box.maxWidth,
                child: field(key),
              ),
          ],
        );
      },
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: StaffScrollPage(
        child: DeskPage(
          reading: true,
          title: deleting
              ? t('Supprimer ce responsable ?', 'Delete guardian?')
              : c.creating
              ? t('Ajouter un responsable', 'Add guardian')
              : t('Modifier le responsable', 'Edit guardian'),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (deleting)
                Text(
                  t(
                    'La fiche de ${profile!.displayName} sera supprimée définitivement.',
                    'This permanently deletes ${profile!.displayName}’s record.',
                  ),
                )
              else ...[
                pairs(identityFields.take(2).toList()),
                pairs(identityFields.skip(2).toList()),
                Text(
                  t('Coordonnées', 'Contact details'),
                  style: context.type.titleMedium,
                ),
                pairs(contactFields),
                Text(
                  t('Notifications et accès', 'Notifications and access'),
                  style: context.type.titleMedium,
                ),
                Column(
                  children: [
                    for (final e in flags.entries)
                      CheckboxListTile(
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        value: e.value,
                        onChanged: busy ? null : (_) => c.toggle(e.key),
                        title: Text(label(e.key)),
                        subtitle: e.key == 'sendAccountInvitation'
                            ? Text(
                                t(
                                  'Une invitation sera envoyée si un courriel est renseigné.',
                                  'An invitation will be sent if an email address is provided.',
                                ),
                              )
                            : null,
                      ),
                  ],
                ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (c.failure case final status?)
                Semantics(
                  liveRegion: true,
                  child: Text(switch (status) {
                    403 => t('Accès refusé.', 'Access denied.'),
                    409 when deleting => t(
                      'D’autres données sont liées à cette fiche.',
                      'Other records still reference this guardian.',
                    ),
                    409 => t(
                      'Vérifiez que cet identifiant est unique.',
                      'Check that the identifier is unique.',
                    ),
                    400 || 422 => t(
                      'Vérifiez le nom, l’identifiant et les coordonnées.',
                      'Check the name, identifier and contact details.',
                    ),
                    _ => t(
                      'Échec de la modification. Réessayez.',
                      'Could not save changes. Try again.',
                    ),
                  }, style: TextStyle(color: context.colors.error)),
                ),
              DeskGroup([
                TextButton(
                  autofocus: deleting,
                  onPressed: busy ? null : c.cancel,
                  child: Text(t('Annuler', 'Cancel')),
                ),
                FilledButton(
                  onPressed: busy ? null : c.submit,
                  style: deleting
                      ? FilledButton.styleFrom(
                          backgroundColor: context.colors.error,
                          foregroundColor: context.colors.onError,
                        )
                      : null,
                  child: Text(
                    deleting
                        ? t('Supprimer', 'Delete')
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
