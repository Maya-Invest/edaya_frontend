import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'catalog_editor_controller.dart';
import 'reference_catalog_controller.dart';

class CatalogEditor extends LScopedView<CatalogEditorController> {
  const CatalogEditor(this.target, {super.key});
  final CatalogTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => CatalogEditorController(
        scope.find<ReferenceCatalogController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, CatalogEditorController controller) {
    final c = controller;
    final t = context.t;
    final deleting = c.deleting;
    void acknowledge() {
      if (!context.mounted) return;
      final message = switch (target.action) {
        CatalogAction.create => t('Catégorie ajoutée', 'Category added'),
        CatalogAction.edit => t('Catégorie modifiée', 'Category updated'),
        CatalogAction.delete => t('Catégorie supprimée', 'Category deleted'),
      };
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    final title = switch (target.action) {
      CatalogAction.create => t('Ajouter une entrée', 'Add entry'),
      CatalogAction.edit => t('Modifier l’entrée', 'Edit entry'),
      CatalogAction.delete => t(
        'Supprimer cette entrée ?',
        'Delete this entry?',
      ),
    };
    final issue = switch (c.failure) {
      CatalogFailure.denied => t('Accès refusé.', 'Access denied.'),
      CatalogFailure.inUse =>
        c.hasStatus
            ? t(
                'Cette entrée est utilisée. Désactivez-la pour conserver les affectations existantes.',
                'This entry is in use. Deactivate it to preserve existing assignments.',
              )
            : t(
                'Réaffectez les matières de cette catégorie avant de la supprimer.',
                'Move subjects to another category before deleting this one.',
              ),
      CatalogFailure.conflict => t(
        'Cette entrée est utilisée ou a changé. Actualisez la liste.',
        'This entry is in use or has changed. Refresh the list.',
      ),
      CatalogFailure.invalid => t(
        'Vérifiez le nom et le nom court.',
        'Check the name and short name.',
      ),
      CatalogFailure.unavailable => t(
        'Impossible de confirmer l’opération. Réessayez.',
        'Could not confirm the change. Try again.',
      ),
      null => null,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          color: context.colors.scrim.withValues(alpha: .36),
          onDismiss: c.close,
          barrierSemanticsDismissible: false,
        ),
        SafeArea(
          minimum: const EdgeInsets.all(Desk.inset),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Desk.maxForm),
              child: Material(
                elevation: 5,
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(Desk.dialogRadius),
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: true,
                  label: title,
                  explicitChildNodes: true,
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape): c.close,
                    },
                    child: FocusScope(
                      autofocus: true,
                      node: c.focus,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(Desk.section),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: Desk.group,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                title,
                                style: context.type.headlineMedium,
                              ),
                            ),
                            if (deleting)
                              Text(
                                target.entry!.label(
                                  c.page.kind,
                                  context.labels,
                                ),
                                style: context.type.titleMedium,
                              )
                            else ...[
                              TextField(
                                autofocus: true,
                                controller: c.name,
                                readOnly: c.saving,
                                onChanged: c.updateName,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: t('Nom *', 'Name *'),
                                ),
                              ),
                              TextField(
                                controller: c.shortName,
                                readOnly: c.saving,
                                onChanged: c.updateShortName,
                                onSubmitted: (_) =>
                                    c.submit(acknowledge: acknowledge),
                                decoration: InputDecoration(
                                  labelText: t('Nom court', 'Short name'),
                                  errorText: c.tooLong
                                      ? t(
                                          '32 caractères maximum',
                                          'Up to 32 characters',
                                        )
                                      : null,
                                ),
                              ),
                              if (c.hasStatus)
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: c.active,
                                  onChanged: c.saving ? null : c.changeStatus,
                                  title: Text(t('Actif', 'Active')),
                                ),
                            ],
                            if (issue != null)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  issue,
                                  style: context.type.bodyMedium?.copyWith(
                                    color: context.colors.error,
                                  ),
                                ),
                              ),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: Desk.related,
                              runSpacing: Desk.related,
                              children: [
                                TextButton(
                                  autofocus: deleting,
                                  onPressed: c.saving ? null : c.close,
                                  child: Text(t('Annuler', 'Cancel')),
                                ),
                                FilledButton(
                                  style: deleting
                                      ? FilledButton.styleFrom(
                                          backgroundColor: context.colors.error,
                                          foregroundColor:
                                              context.colors.onError,
                                        )
                                      : null,
                                  onPressed: c.ready
                                      ? () => c.submit(acknowledge: acknowledge)
                                      : null,
                                  child: Text(
                                    c.saving
                                        ? t('En cours…', 'Working…')
                                        : deleting
                                        ? t('Supprimer', 'Delete')
                                        : t('Enregistrer', 'Save'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
