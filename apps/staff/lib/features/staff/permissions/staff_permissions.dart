import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/permission_profiles/permission_labels.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../staff_profile_controller.dart';
import '../staff_access.dart';
import 'staff_permission_editor_controller.dart';
import 'staff_permission_editor.dart';
import 'staff_permissions_controller.dart';

class StaffPermissions extends LScopedView<StaffPermissionsController> {
  const StaffPermissions({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<StaffPermissionsController>(
        () => StaffPermissionsController(scope.find<StaffProfileController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    StaffPermissionsController controller,
  ) {
    final c = controller,
        t = context.t,
        labels = PermissionLabels(context.labels.language);
    if (!c.canLoad) return Text(t('Accès refusé', 'Access denied'));
    return result(context, c, (data) {
      String scopes(List<Json> values) => {
        for (final row in values)
          if (row['kind'] == 'school')
            t('École entière', 'School-wide')
          else
            [
              data.labels[scopeKey(row)] ??
                  labels.scope(row['grain'] ?? row['kind']),
              if (data.missing.contains(scopeKey(row)))
                t('Ressource introuvable', 'Missing resource'),
            ].join(' · '),
      }.join(', ');
      final enabled = c.manage && !c.busy;
      final profiles = data.catalog.profiles;
      Widget summary(
        Json row,
        String code,
        List<Json> effective, {
        String? shadowed,
      }) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Desk.micro,
        children: [
          Text(labels.action(code), style: context.type.titleSmall),
          if (effective.isNotEmpty)
            Text(scopes(effective))
          else if (shadowed != null)
            Text('${t('Déjà accordé par', 'Already covered by')} $shadowed')
          else
            Text(t('Aucun accès effectif', 'No effective access')),
          for (final w in rows(row['warnings'] ?? []))
            if (w['permission'] == code && w['reason'] != 'shadowed')
              Text(
                w['reason'] == 'missing_scope'
                    ? t('Périmètre manquant', 'Missing scope')
                    : t('Périmètre non valide', 'Invalid scope'),
                style: TextStyle(color: context.colors.error),
              ),
        ],
      );
      Widget heading(String key, String title) => TextButton.icon(
        onPressed: () => c.toggle(key),
        icon: Icon(c.expanded(key) ? Icons.expand_less : Icons.expand_more),
        label: Text(title),
      );
      Widget profile(int i, Json row) {
        final String id = row['profileId'];
        final profile = profiles[id];
        final effective = c.effective(binding: row['id']);
        final key = 'profile-$id';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.related,
          children: [
            DeskGroup([
              heading(
                key,
                profile?.name ??
                    t('Profil indisponible', 'Unavailable profile'),
              ),
              if (c.manage) ...[
                if (profile != null)
                  IconButton(
                    tooltip: t('Modifier les périmètres', 'Edit scopes'),
                    onPressed: enabled
                        ? () => c.action('apply-profile', id)
                        : null,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                if (i > 0)
                  IconButton(
                    tooltip: t('Monter', 'Move up'),
                    onPressed: enabled ? () => c.move(i, -1) : null,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                if (i + 1 < data.bindings.length)
                  IconButton(
                    tooltip: t('Descendre', 'Move down'),
                    onPressed: enabled ? () => c.move(i, 1) : null,
                    icon: const Icon(Icons.arrow_downward),
                  ),
                IconButton(
                  tooltip: t('Retirer le profil', 'Remove profile'),
                  onPressed: enabled
                      ? () => c.action('remove-profile', id)
                      : null,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ]),
            if (!c.expanded(key) && effective.isNotEmpty)
              Text(scopes(effective)),
            if (!c.expanded(key) && rows(row['warnings'] ?? []).isNotEmpty)
              Text(
                t(
                  'Vérifiez les périmètres du profil.',
                  'Review profile scopes.',
                ),
              ),
            if (c.expanded(key) && profile != null)
              for (final code in profile.permissions)
                summary(
                  row,
                  code,
                  c.effective(binding: row['id'], code: code),
                  shadowed: c.shadowed(row, code),
                ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (c.mode case final mode?)
            StaffDialog(
              scroll: true,
              wide: true,
              onDismiss: c.person.page.dismiss,
              child: StaffPermissionEditor(mode, c.target),
            ),
          DeskCollectionToolbar(
            primary: c.manage
                ? FilledButton.icon(
                    icon: const Icon(Icons.add),
                    onPressed: enabled
                        ? () => c.action('add-permission')
                        : null,
                    label: Text(
                      t('Ajouter une autorisation', 'Add permission'),
                    ),
                  )
                : null,
            heading: t('Accès attribués', 'Assigned access'),
            menu: c.manage
                ? DeskCollectionMenu(
                    label: t('Actions des autorisations', 'Permission actions'),
                    commands: {
                      t('Appliquer un profil', 'Apply profile'): enabled
                          ? () => c.action('apply-profile')
                          : null,
                      t('Modifier les valeurs par défaut', 'Edit defaults'):
                          enabled ? () => c.action('default-scopes') : null,
                    },
                  )
                : null,
          ),
          if (c.busy) const LinearProgressIndicator(),
          if (c.failed)
            Text(
              t('Ordre inchangé. Réessayez.', 'Order unchanged. Try again.'),
              style: TextStyle(color: context.colors.error),
            ),
          Text(
            t('Périmètres par défaut', 'Default scopes'),
            style: context.type.titleMedium,
          ),
          Text(
            data.defaults.isEmpty
                ? t('Aucun périmètre par défaut.', 'No default scopes.')
                : scopes(data.defaults),
          ),
          if (data.bindings.isNotEmpty) ...[
            const Divider(),
            DeskCollectionToolbar(
              heading: t(
                'Profils par ordre de priorité',
                'Profiles in priority order',
              ),
              summary: context.labels.resultCount(data.bindings.length),
            ),
            for (final (i, row) in data.bindings.indexed) profile(i, row),
          ],
          const Divider(),
          if (data.manual.isEmpty)
            Text(
              t(
                'Aucune autorisation individuelle.',
                'No individual permissions.',
              ),
            )
          else
            DeskCollectionToolbar(
              heading: t(
                'Autorisations individuelles',
                'Individual permissions',
              ),
              summary: context.labels.resultCount(data.manual.length),
              expanded: c.expanded('manual'),
              onToggle: () => c.toggle('manual'),
            ),
          if (c.expanded('manual'))
            for (final row in data.manual) ...[
              summary(
                row,
                row['permission'],
                c.effective(assignment: row['id']),
              ),
              DeskGroup([
                Text(
                  [
                    row['status'] == 'expired'
                        ? t('Expiré', 'Expired')
                        : context.status(row['status'] ?? 'active'),
                    if (row['startsAt'] != null)
                      '${t('Du', 'From')} ${StaffPermissionEditorController.local(row['startsAt'])}',
                    if (row['endsAt'] != null)
                      '${t('Au', 'Until')} ${StaffPermissionEditorController.local(row['endsAt'])}',
                  ].join(' · '),
                ),
                if (c.manage) ...[
                  if (data.catalog.assignable.contains(row['permission']))
                    IconButton(
                      tooltip: t('Modifier l’autorisation', 'Edit permission'),
                      onPressed: enabled
                          ? () => c.action('add-permission', row['id'])
                          : null,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  IconButton(
                    tooltip: t('Supprimer l’autorisation', 'Remove permission'),
                    onPressed: enabled
                        ? () => c.action('delete-permission', row['id'])
                        : null,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ]),
            ],
        ],
      );
    });
  }
}
