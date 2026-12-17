import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';

import 'package:levit_flutter/levit_flutter.dart';
import 'permission_labels.dart';
import 'permission_profile_editor.dart';
import 'permission_profile_service.dart';
import 'permission_profiles_controller.dart';

class PermissionProfilesPage extends LScopedView<PermissionProfilesController> {
  const PermissionProfilesPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<PermissionProfilesController>(
        () => PermissionProfilesController(
          scope.find<StaffSession>(),
          work,
          scope.find<StaffRouter>(),
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    PermissionProfilesController controller,
  ) {
    final c = controller;
    if (!c.current) return const SizedBox.shrink();
    return result(context, c, (catalog) {
      final target = c.target;
      final selected = c.selected;
      return StaffLayers(
        dialog: target == null ? null : PermissionProfileEditor(target),
        wide: true,
        onCancel: c.dismiss,
        panel: selected == null
            ? null
            : StaffScrollPage(
                key: PageStorageKey(selected.id),
                child: _detail(context, c, catalog, selected),
              ),
        onClose: c.back,
        child: SingleChildScrollView(
          key: const PageStorageKey('permission-profiles'),
          child: _list(context, c, catalog),
        ),
      );
    });
  }

  Widget _list(
    BuildContext context,
    PermissionProfilesController c,
    PermissionCatalog catalog,
  ) {
    final t = context.t;
    final list = c.matches;
    final wide = Desk.showGrid(
      MediaQuery.sizeOf(context).width,
      5,
      MediaQuery.textScalerOf(context),
    );
    return DeskPage(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.group,
        children: [
          DeskCollectionToolbar(
            primary: c.manage
                ? FilledButton.icon(
                    focusNode: c.createFocus,
                    onPressed: () => c.edit(ProfileAction.create),
                    icon: const Icon(Icons.add, size: Desk.icon),
                    label: Text(t('Ajouter un profil', 'Add profile')),
                  )
                : null,
            search: DeskSearchField(
              field: c.field,
              label: t('Rechercher', 'Search'),
              submit: c.submit,
              onChanged: c.search,
            ),
            summary: context.labels.resultCount(list.length),
            menu: DeskCollectionMenu(
              commands: {t('Exporter en CSV', 'Export CSV'): c.export},
              label: t('Actions du tableau', 'Table actions'),
            ),
          ),
          if (c.notice case final notice?) _notice(context, notice),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Desk.inset),
              child: Text(
                catalog.profiles.isEmpty
                    ? t('Aucun profil créé.', 'No profiles yet.')
                    : t('Aucun résultat.', 'No matches.'),
              ),
            ),
          Column(
            children: [
              if (wide && list.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(Desk.inset),
                  child: _columns(
                    context,
                    Text(t('Nom', 'Name')),
                    Text(t('Permissions', 'Permissions')),
                    Text(t('Personnel', 'Staff')),
                    const SizedBox(width: Desk.icon),
                  ),
                ),
              for (final row in list) ...[
                const Divider(height: 1),
                Semantics(
                  button: true,
                  child: InkWell(
                    focusNode: c.rowFocus(row.id),
                    onTap: () => c.inspect(row),
                    child: Padding(
                      padding: const EdgeInsets.all(Desk.inset),
                      child: _columns(
                        context,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: Desk.micro,
                          children: [
                            Text(row.name, style: context.type.titleSmall),
                            if (row.description.isNotEmpty)
                              Text(
                                row.description,
                                style: context.type.bodySmall,
                              ),
                            if (!wide) _totals(context, row, catalog),
                          ],
                        ),
                        wide ? Text('${row.permissions.length}') : null,
                        wide ? Text('${catalog.bound(row.id)}') : null,
                        const Icon(Icons.chevron_right, size: Desk.icon),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _columns(
    BuildContext context,
    Widget name,
    Widget? grants,
    Widget? staff,
    Widget arrow,
  ) => Row(
    spacing: Desk.inset,
    children: [
      Expanded(flex: 3, child: name),
      if (grants != null) Expanded(child: grants),
      if (staff != null) Expanded(child: staff),
      arrow,
    ],
  );
  Widget _totals(
    BuildContext context,
    PermissionProfile row,
    PermissionCatalog catalog,
  ) => DeskGroup([
    Text('Permissions · ${row.permissions.length}'),
    Text('${context.t('Personnel', 'Staff')} · ${catalog.bound(row.id)}'),
  ]);
  Widget _notice(BuildContext context, ProfileNotice notice) {
    final t = context.t;
    return Semantics(
      liveRegion: true,
      child: Text(switch (notice) {
        ProfileNotice.saved => t('Profil enregistré.', 'Profile saved.'),
        ProfileNotice.deleted => t('Profil supprimé.', 'Profile deleted.'),
        ProfileNotice.exported => t('Export terminé.', 'Export complete.'),
        ProfileNotice.exportFailed => t('Échec de l’export.', 'Export failed.'),
        ProfileNotice.missing => t(
          'Ce profil est introuvable.',
          'Profile not found.',
        ),
      }),
    );
  }

  DeskPage _detail(
    BuildContext context,
    PermissionProfilesController c,
    PermissionCatalog catalog,
    PermissionProfile row,
  ) {
    final t = context.t;
    final labels = PermissionLabels(context.labels.language);
    final groups = catalog.groups(row.permissions);
    return DeskPage(
      title: row.name,
      reading: true,
      primary: DeskGroup([
        TextButton.icon(
          focusNode: c.detailFocus,
          onPressed: c.back,
          icon: const Icon(Icons.arrow_back, size: Desk.icon),
          label: Text(t('Profils', 'Profiles')),
        ),
      ]),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (c.notice case final notice?) _notice(context, notice),
          if (row.shortName.isNotEmpty && row.shortName != row.name)
            Text(
              t(
                'Nom court · ${row.shortName}',
                'Short name · ${row.shortName}',
              ),
            ),
          if (row.description.isNotEmpty) SelectableText(row.description),
          DeskCollectionToolbar(
            heading: 'Permissions · ${row.permissions.length}',
            summary: "${t('Personnel', 'Staff')} · ${catalog.bound(row.id)}",
            primary: c.manage
                ? FilledButton(
                    onPressed: () => c.edit(ProfileAction.edit, row),
                    child: Text(t('Modifier', 'Edit')),
                  )
                : null,
            menu: c.manage
                ? DeskCollectionMenu(
                    label: t('Actions du profil', 'Profile actions'),
                    commands: {
                      t('Supprimer', 'Delete'): () =>
                          c.edit(ProfileAction.delete, row),
                    },
                  )
                : null,
          ),
          Text(
            t(
              'Les périmètres indiqués sont les choix possibles lors de l’affectation.',
              'Scope types show what can be selected when assigning this profile.',
            ),
            style: context.type.bodySmall,
          ),
          if (groups.isEmpty) Text(t('Aucune permission.', 'No permissions.')),
          for (final group in groups.entries) ...[
            const Divider(height: 1),
            Text(labels.group(group.key), style: context.type.titleMedium),
            ...permissionItems(context, group.value, labels),
          ],
        ],
      ),
    );
  }
}
