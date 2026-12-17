import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/features/permission_profiles/permission_labels.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profile_editor.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../staff_scope_picker.dart';
import 'staff_permission_editor_controller.dart';
import 'staff_permissions_controller.dart';

class StaffPermissionEditor
    extends LScopedView<StaffPermissionEditorController> {
  const StaffPermissionEditor(this.mode, this.target, {super.key});
  final String mode;
  final String? target;
  @override
  List<Object?> get args => [mode, target];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<StaffPermissionEditorController>(
        () => StaffPermissionEditorController(
          scope.find<StaffPermissionsController>(),
          mode,
          target,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    StaffPermissionEditorController controller,
  ) {
    final c = controller,
        t = context.t,
        labels = PermissionLabels(context.labels.language);
    final catalog = c.data.catalog;
    final options = c.manual
        ? {for (final code in catalog.assignable) code: labels.action(code)}
        : {for (final p in catalog.profiles.values) p.id: p.name};
    final ordered = options.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final selected = options.containsKey(c.key) ? c.key : null;
    final status = {
      'active': t('Actif', 'Active'),
      'inactive': t('Inactif', 'Inactive'),
      'expired': t('Expiré', 'Expired'),
    };
    Widget date(TextEditingController field, String label) => TextField(
      controller: field,
      readOnly: c.busy,
      onChanged: (_) => c.changed(),
      decoration: InputDecoration(
        labelText: label,
        hintText: '2026-09-01 08:00',
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(switch (mode) {
          'default-scopes' => t('Périmètres par défaut', 'Default scopes'),
          'delete-permission' => t(
            'Supprimer cette autorisation ?',
            'Remove this permission?',
          ),
          'remove-profile' => t('Retirer ce profil ?', 'Remove this profile?'),
          'apply-profile' =>
            target == null
                ? t('Appliquer un profil', 'Apply profile')
                : t('Modifier les périmètres du profil', 'Edit profile scopes'),
          _ =>
            target == null
                ? t('Ajouter une autorisation', 'Add permission')
                : t('Modifier l’autorisation', 'Edit permission'),
        }, style: context.type.titleMedium),
        if (c.removing)
          Text(
            options[c.key] ??
                (c.manual
                    ? labels.action(c.key!)
                    : t('Profil indisponible', 'Unavailable profile')),
          )
        else ...[
          if (!c.defaults)
            if (options.isEmpty)
              Text(
                c.manual
                    ? t(
                        'Aucune autorisation disponible.',
                        'No available permissions.',
                      )
                    : t('Aucun profil disponible.', 'No available profiles.'),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: selected,
                menuMaxHeight: 320,
                isExpanded: true,
                itemHeight: null,
                selectedItemBuilder: (_) => [
                  for (final e in ordered)
                    Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
                decoration: InputDecoration(
                  labelText: c.manual
                      ? t('Autorisation', 'Permission')
                      : t('Profil d’accès', 'Access profile'),
                ),
                items: [
                  for (final e in ordered)
                    DropdownMenuItem(
                      value: e.key,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Desk.related,
                        ),
                        child: Text(e.value),
                      ),
                    ),
                ],
                onChanged: c.busy ? null : c.choose,
              ),
          if (c.resources) ...[
            if (!c.defaults)
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  t(
                    'Inclure les périmètres par défaut',
                    'Include default scopes',
                  ),
                ),
                subtitle: c.data.defaults.isEmpty
                    ? Text(
                        t('Aucun périmètre par défaut.', 'No default scopes.'),
                      )
                    : null,
                value: c.useDefault,
                onChanged: c.busy ? null : (_) => c.toggle(),
              ),
            IgnorePointer(
              ignoring: c.busy,
              child: StaffScopePicker(
                key: ValueKey(c.key),
                policy: c.policy,
                values: c.scopes,
                onChanged: c.setScopes,
                labels: c.data.labels,
              ),
            ),
          ],
          if (c.manual) ...[
            DropdownButtonFormField<String>(
              initialValue: c.status,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Statut', 'Status')),
              items: [
                for (final e in status.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: c.busy ? null : c.setStatus,
            ),
            Text(
              t(
                'Dates facultatives en heure locale · AAAA-MM-JJ HH:MM',
                'Optional dates in local time · YYYY-MM-DD HH:MM',
              ),
            ),
            date(c.start, t('Début', 'Starts')),
            date(c.end, t('Fin', 'Ends')),
          ],
          if (c.impact case final review?)
            permissionImpact(context, review, labels),
        ],
        if (c.busy) const LinearProgressIndicator(),
        if (c.failure case final code?)
          Semantics(
            liveRegion: true,
            child: Text(switch (code) {
              400 || 422 => t(
                'Vérifiez les choix, les dates et les périmètres.',
                'Check selections, dates and scopes.',
              ),
              403 => t('Accès refusé.', 'Access denied.'),
              409 => t(
                'Conflit avec les autorisations existantes.',
                'Conflicts with existing permissions.',
              ),
              _ => t(
                'Opération impossible. Réessayez.',
                'Request failed. Try again.',
              ),
            }, style: TextStyle(color: context.colors.error)),
          ),
        DeskGroup([
          TextButton(
            onPressed: c.busy ? null : c.cancel,
            child: Text(t('Annuler', 'Cancel')),
          ),
          if (c.removing || c.defaults || selected != null)
            FilledButton(
              onPressed: c.busy ? null : c.submit,
              style: c.removing
                  ? FilledButton.styleFrom(
                      backgroundColor: context.colors.error,
                      foregroundColor: context.colors.onError,
                    )
                  : null,
              child: Text(
                c.removing
                    ? t('Confirmer le retrait', 'Confirm removal')
                    : c.impact == null
                    ? t('Vérifier les changements', 'Review changes')
                    : t('Enregistrer', 'Save'),
              ),
            ),
        ]),
      ],
    );
  }
}
