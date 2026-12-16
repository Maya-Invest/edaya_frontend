import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/reference_catalog/catalog_siblings.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'discipline_catalog_controller.dart';
import 'discipline_editor_controller.dart';

String _kind(BuildContext context, MeasureKind? kind) => switch (kind) {
  null => context.t('Tous', 'All'),
  MeasureKind.sanction => context.t('Sanction', 'Sanction'),
  MeasureKind.reward => context.t('Récompense', 'Reward'),
};

class DisciplineCatalogPage extends LScopedView<DisciplineCatalogController> {
  const DisciplineCatalogPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => DisciplineCatalogController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    DisciplineCatalogController controller,
  ) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    final target = c.target;
    final items = c.matches;
    final page = SingleChildScrollView(
      key: const PageStorageKey('discipline-catalog'),
      child: DeskPage(
        body: result(
          context,
          c,
          (_) => Column(
            spacing: Desk.inset,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.action != null && target == null)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      c.manage
                          ? t('Action introuvable.', 'Action not found.')
                          : t('Lecture seule.', 'Read only.'),
                    ),
                    TextButton(
                      onPressed: c.dismiss,
                      child: Text(t('Fermer', 'Dismiss')),
                    ),
                  ],
                ),
              DeskCollectionToolbar(
                filter: DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.kind == null ? 0 : 1,
                  children: [
                    for (final kind in MeasureKind.values)
                      MenuItemButton(
                        leadingIcon: Icon(c.kind == kind ? Icons.check : null),
                        onPressed: () => c.toggleKind(kind),
                        child: Text(_kind(context, kind)),
                      ),
                  ],
                ),
                resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                reset: c.kind != null ? () => c.filter(null) : null,
                primary: c.manage && c.data != null
                    ? FilledButton.icon(
                        onPressed: () => c.open(DisciplineTask.create),
                        icon: const Icon(Icons.add, size: Desk.icon),
                        label: Text(t('Ajouter', 'Add')),
                      )
                    : null,
                search: DeskSearchField(
                  field: c.search,
                  label: t('Nom ou description', 'Name or description'),
                  submit: c.submit,
                  onChanged: c.type,
                ),

                summary: context.labels.resultCount(items.length),
                menu: CatalogSiblings(
                  commands: {
                    t('Actualiser', 'Refresh'): c.refresh,
                    t('Exporter en CSV', 'Export CSV'): c.export,
                  },
                ),
              ),
              if (c.exported != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    c.exported!
                        ? t('Exporté', 'Exported')
                        : t('Échec de l’export.', 'Export failed.'),
                  ),
                ),
              const Divider(height: 1),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Desk.section),
                  child: Center(
                    child: Text(
                      c.filtered
                          ? t(
                              'Aucune action ne correspond à ces critères.',
                              'No actions match these filters.',
                            )
                          : t(
                              'Aucune sanction ni récompense enregistrée.',
                              'No sanctions or rewards yet.',
                            ),
                      textAlign: TextAlign.center,
                      style: context.type.bodyMedium,
                    ),
                  ),
                ),
              for (final item in items) ...[
                _Measure(item, key: ValueKey(item['id'])),
                const Divider(height: 1),
              ],
            ],
          ),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: target != null,
          child: ExcludeSemantics(excluding: target != null, child: page),
        ),
        if (target != null)
          StaffDialog(
            framed: target.task == DisciplineTask.delete,
            onDismiss: c.dismiss,
            child: _Editor(target, key: ValueKey(target)),
          ),
      ],
    );
  }
}

class _Measure extends LView<DisciplineCatalogController> {
  const _Measure(this.item, {super.key});
  final Json item;
  @override
  Widget buildView(
    BuildContext context,
    DisciplineCatalogController controller,
  ) {
    final c = controller;
    final t = context.t;
    final kind = MeasureKind.values.byName(item['kind']);
    final days = item['defaultDurationDays'];
    final severity = item['severity'];
    final description = item['description'];
    final name = item['name'];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Desk.related,
            children: [
              Text(name, style: context.type.titleSmall),
              DeskGroup([
                DeskStatus(
                  _kind(context, kind),
                  tone: kind == MeasureKind.sanction
                      ? DeskTone.warning
                      : DeskTone.success,
                ),
                if (severity != null)
                  Text(
                    t('Gravité $severity', 'Severity $severity'),
                    style: context.type.bodySmall,
                  ),
                if (days != null)
                  Text(
                    t(
                      '$days jour${days == 1 ? '' : 's'}',
                      '$days day${days == 1 ? '' : 's'}',
                    ),
                    style: context.type.bodySmall,
                  ),
              ]),
              if (description != null && description != name)
                Text(description, style: context.type.bodyMedium),
            ],
          ),
        ),
        if (c.manage)
          PopupMenuButton<DisciplineTask>(
            tooltip: t('Actions · $name', 'Actions · $name'),
            onSelected: (task) => c.open(task, item),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: DisciplineTask.edit,
                child: Text(t('Modifier', 'Edit')),
              ),
              PopupMenuItem(
                value: DisciplineTask.delete,
                child: Text(t('Supprimer', 'Delete')),
              ),
            ],
          ),
      ],
    );
  }
}

class _Editor extends LScopedView<DisciplineEditorController> {
  const _Editor(this.target, {super.key});
  final TaskTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => DisciplineEditorController(
        scope.find<DisciplineCatalogController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    DisciplineEditorController controller,
  ) {
    final c = controller;
    final t = context.t;
    final problem = switch (c.failure) {
      TaskFailure.forbidden =>
        c.deleting
            ? t(
                'Cette action est utilisée ou sa suppression est interdite.',
                'This action is in use or you lack permission to delete it.',
              )
            : t('Accès refusé.', 'Access denied.'),
      TaskFailure.invalid => t('Vérifiez les valeurs.', 'Check the values.'),
      TaskFailure.unavailable => t(
        'Impossible de confirmer la modification. Réessayez.',
        'Could not confirm the change. Try again.',
      ),
      null => null,
    };
    final error = problem == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Text(problem, style: TextStyle(color: context.colors.error)),
          );
    final cancel = TextButton(
      autofocus: c.deleting,
      onPressed: c.saving ? null : c.close,
      child: Text(t('Annuler', 'Cancel')),
    );
    final content = c.deleting
        ? AlertDialog(
            constraints: const BoxConstraints(maxWidth: Desk.maxForm),
            scrollable: true,
            title: Text(t('Supprimer cette action ?', 'Delete this action?')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.inset,
              children: [Text(target.item!['name']), ?error],
            ),
            actions: [
              cancel,
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: context.colors.error,
                  foregroundColor: context.colors.onError,
                ),
                onPressed: c.saving ? null : c.submit,
                child: Text(t('Supprimer', 'Delete')),
              ),
            ],
          )
        : StaffScrollPage(
            child: DeskPage(
              title: c.creating
                  ? t('Ajouter une action', 'Add action')
                  : t('Modifier l’action', 'Edit action'),
              reading: true,
              body: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Desk.maxForm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.group,
                    children: [
                      DeskGroup([
                        for (final kind in MeasureKind.values)
                          ChoiceChip(
                            label: Text(_kind(context, kind)),
                            selected: kind == c.kind,
                            showCheckmark: false,
                            onSelected: c.saving ? null : (_) => c.choose(kind),
                          ),
                      ]),
                      for (final key in DisciplineEditorController.keys)
                        _field(context, c, key),
                      ?error,
                      DeskGroup([
                        FilledButton(
                          onPressed: c.saving ? null : c.submit,
                          child: Text(
                            c.saving
                                ? t('Enregistrement…', 'Saving…')
                                : t('Enregistrer', 'Save'),
                          ),
                        ),
                        cancel,
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          );
    final editor = CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: FocusScope(node: c.focus, autofocus: true, child: content),
    );
    if (!c.deleting) return editor;
    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          color: context.colors.scrim.withValues(alpha: .32),
          onDismiss: c.close,
        ),
        editor,
      ],
    );
  }

  Widget _field(
    BuildContext context,
    DisciplineEditorController c,
    String key,
  ) {
    final t = context.t;
    final label = switch (key) {
      'name' => t('Nom', 'Name'),
      'shortName' => t('Nom court', 'Short name'),
      'severity' => t('Gravité', 'Severity'),
      'defaultDurationDays' => t(
        'Durée par défaut (jours)',
        'Default duration (days)',
      ),
      _ => 'Description',
    };
    final number = key == 'severity' || key == 'defaultDurationDays';
    final issue = switch (key) {
      'name' => t('Saisissez un nom.', 'Enter a name.'),
      'shortName' => t(
        'Utilisez entre 1 et 32 caractères.',
        'Use 1 to 32 characters.',
      ),
      _ => t('Saisissez un entier positif.', 'Enter a positive whole number.'),
    };
    return TextField(
      controller: c.fields[key],
      focusNode: c.nodes[key],
      autofocus: key == 'name',
      readOnly: c.saving,
      onChanged: (_) => c.changed(key),
      keyboardType: number ? TextInputType.number : TextInputType.text,
      textInputAction: key == 'description'
          ? TextInputAction.done
          : TextInputAction.next,
      onSubmitted: key == 'description' ? (_) => c.submit() : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: number || key == 'description'
            ? t('Facultatif', 'Optional')
            : null,
        errorText: c.invalid(key) ? issue : null,
        errorMaxLines: 4,
      ),
    );
  }
}
