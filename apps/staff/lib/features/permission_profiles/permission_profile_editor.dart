import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'permission_labels.dart';
import 'permission_profile_editor_controller.dart';
import 'permission_profile_service.dart';
import 'permission_profiles_controller.dart';

class PermissionProfileEditor
    extends LScopedView<PermissionProfileEditorController> {
  const PermissionProfileEditor(this.target, {super.key});
  final EditorTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<PermissionProfileEditorController>(
        () => PermissionProfileEditorController(
          scope.find<PermissionProfilesController>(),
          target,
          confirmDiscard,
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    PermissionProfileEditorController controller,
  ) {
    final c = controller;
    final t = context.t;
    final labels = PermissionLabels(context.labels.language);
    final busy = c.busy;
    final cancel = TextButton(
      autofocus: c.deleting,
      onPressed: busy ? null : c.cancel,
      child: Text(t('Annuler', 'Cancel')),
    );
    final action = FilledButton(
      onPressed: busy ? null : c.submit,
      style: c.deleting
          ? FilledButton.styleFrom(
              backgroundColor: context.colors.error,
              foregroundColor: context.colors.onError,
            )
          : null,
      child: Text(
        c.deleting
            ? t('Supprimer', 'Delete')
            : c.needsReview
            ? t('Examiner l’impact', 'Review impact')
            : t('Enregistrer', 'Save'),
      ),
    );
    final actions = DeskGroup([cancel, action]);
    final impact = c.impact;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: DeskPage(
                reading: true,
                title: c.deleting
                    ? t('Supprimer ce profil ?', 'Delete profile?')
                    : c.editing
                    ? t('Modifier le profil', 'Edit profile')
                    : t('Ajouter un profil', 'Add profile'),
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.inset,
                  children: [
                    if (busy) const LinearProgressIndicator(),
                    if (c.failure case final failure?)
                      Semantics(
                        liveRegion: true,
                        child: Text(switch (failure) {
                          ProfileFailure.denied => t(
                            'Accès refusé. Vérifiez vos droits.',
                            'Access denied. Check your permissions.',
                          ),
                          ProfileFailure.invalid => t(
                            'Vérifiez les valeurs ou actualisez ce profil.',
                            'Check these values or reload this profile.',
                          ),
                          ProfileFailure.unavailable => t(
                            'Impossible de confirmer la modification. Actualisez avant de réessayer.',
                            'Could not confirm the change. Refresh before retrying.',
                          ),
                        }, style: TextStyle(color: context.colors.error)),
                      ),
                    if (c.deleting) ...[
                      Text(
                        target.profile!.name,
                        style: context.type.titleMedium,
                      ),
                      Text(
                        t(
                          'Le profil sera retiré du catalogue. Personnel associé · ${c.bound}',
                          'The profile will be removed from the catalog. Assigned staff · ${c.bound}',
                        ),
                      ),
                      actions,
                    ] else ...[
                      if (c.bound > 0)
                        Text(
                          t(
                            'Personnel concerné · ${c.bound}',
                            'Assigned staff · ${c.bound}',
                          ),
                        ),
                      TextField(
                        autofocus: true,
                        controller: c.name,
                        focusNode: c.nameFocus,
                        readOnly: busy,
                        onChanged: c.rename,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: t('Nom', 'Name'),
                          errorText: c.invalid == 'name'
                              ? t('Champ obligatoire.', 'Required.')
                              : null,
                        ),
                      ),
                      TextField(
                        controller: c.shortName,
                        focusNode: c.shortFocus,
                        readOnly: busy,
                        onChanged: c.changed,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: t('Nom court', 'Short name'),
                          errorText: c.invalid == 'shortName'
                              ? t(
                                  'De 1 à 32 caractères.',
                                  'Use 1 to 32 characters.',
                                )
                              : null,
                        ),
                      ),
                      TextField(
                        controller: c.description,
                        readOnly: busy,
                        onChanged: c.changed,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      if (impact != null) ...[
                        Focus(
                          focusNode: c.reportFocus,
                          child: permissionImpact(context, impact, labels),
                        ),
                      ],
                      const Divider(height: 1),
                      Text(
                        t(
                          'Permissions sélectionnées · ${c.selected.length}',
                          'Selected permissions · ${c.selected.length}',
                        ),
                        style: context.type.titleMedium,
                      ),
                      Text(
                        t(
                          'Les périmètres se définissent lors de l’affectation du profil.',
                          'Choose scopes when assigning the profile.',
                        ),
                        style: context.type.bodySmall,
                      ),
                      DeskGroup([
                        SizedBox(
                          width: Desk.search,
                          child: DeskSearchField(
                            field: c.search,
                            label: t('Filtrer', 'Filter'),
                            submit: c.filter,
                            onChanged: c.filter,
                          ),
                        ),
                        if (c.filtered)
                          TextButton(
                            onPressed: c.clear,
                            child: Text(t('Effacer', 'Clear')),
                          ),
                      ]),
                      _checklist(context, c, labels),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (!c.deleting) ...[
            const Divider(height: 1),
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: Desk.related,
                horizontal: context.inset,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Desk.maxReading),
                child: Align(alignment: Alignment.centerRight, child: actions),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _checklist(
    BuildContext context,
    PermissionProfileEditorController c,
    PermissionLabels labels,
  ) {
    final groups = c.options(labels);
    if (groups.isEmpty) {
      return Text(context.t('Aucun résultat.', 'No matches.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Desk.inset),
            child: Text(
              labels.group(group.key),
              style: context.type.titleMedium,
            ),
          ),
          ...permissionItems(context, group.value, labels, editor: c),
        ],
      ],
    );
  }
}

Widget permissionImpact(
  BuildContext context,
  Impact impact,
  PermissionLabels labels,
) {
  final t = context.t;
  final kinds = {
    'added': t('Ajouts', 'Added'),
    'changed': t('Modifications', 'Changed'),
    'removed': t('Retraits', 'Removed'),
  };
  String subject(Map<String, dynamic> row) =>
      '${row['staffName']} · ${impact.year(row)} · ${labels.action(row['permission'])}';
  return Semantics(
    liveRegion: true,
    child: DeskPanel(
      children: [
        Text(
          t('Aperçu des changements', 'Impact preview'),
          style: context.type.titleMedium,
        ),
        DeskGroup([
          for (final kind in kinds.entries)
            Text('${kind.value} · ${impact.count(kind.key)}'),
        ]),
        for (final (i, row) in impact.changes.indexed)
          Text(
            [
              subject(row),
              kinds[row['change']] ?? row['change'],
              if (impact.scope(i).isNotEmpty) impact.scope(i),
            ].join(' · '),
          ),
        for (final warning in impact.warnings)
          Text(
            '${subject(warning)} · ${switch (warning['reason']) {
              'missing_scope' => t('Aucun périmètre applicable. Accès non accordé.', 'No applicable scope. Access will not be granted.'),
              'invalid_scope' => t('Périmètre non valide exclu.', 'Invalid scope excluded.'),
              _ => warning['reason'],
            }}',
          ),
      ],
    ),
  );
}

Iterable<Widget> permissionItems(
  BuildContext context,
  List<PermissionOption> items,
  PermissionLabels labels, {
  PermissionProfileEditorController? editor,
}) sync* {
  final common = items.commonScopeTypes;
  Widget types(List<String> scopes) =>
      Text(scopes.map(labels.scope).join(' · '), style: context.type.bodySmall);
  if (common.isNotEmpty) yield types(common);
  for (final option in items) {
    final title = DeskGroup([
      Text(labels.action(option.code), style: context.type.bodyMedium),
      if (common.isEmpty && option.scopes.isNotEmpty) types(option.scopes),
    ]);
    if (editor == null) {
      yield title;
    } else {
      yield CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: editor.selected.contains(option.code),
        onChanged: editor.busy ? null : (_) => editor.toggle(option.code),
        title: title,
      );
    }
  }
}
