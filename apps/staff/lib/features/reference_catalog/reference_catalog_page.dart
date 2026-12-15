import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'catalog_editor.dart';
import 'catalog_siblings.dart';
import 'reference_catalog_controller.dart';
import 'reference_catalog_service.dart';

export 'reference_catalog_service.dart' show ReferenceCatalogKind;

class ReferenceCatalogPage extends LScopedView<ReferenceCatalogController> {
  const ReferenceCatalogPage(this.kind, {super.key});
  final ReferenceCatalogKind kind;
  @override
  List<Object?> get args => [kind];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => ReferenceCatalogController(scope.find<AppShellController>(), kind),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    ReferenceCatalogController controller,
  ) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    final target = c.target;
    final rows = c.visible(context.labels);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: target != null,
          child: ExcludeSemantics(
            excluding: target != null,
            child: SingleChildScrollView(
              child: DeskPage(
                title: kind.title(context.labels),
                refresh: IconButton(
                  tooltip: t('Actualiser', 'Refresh'),
                  onPressed: c.refresh,
                  icon: const Icon(Icons.refresh),
                ),
                primary: DeskGroup([
                  const CatalogSiblings(),
                  if (c.manage && c.data != null)
                    FilledButton.icon(
                      onPressed: c.create,
                      icon: const Icon(Icons.add, size: Desk.icon),
                      label: Text(t('Ajouter', 'Add')),
                    ),
                ]),
                body: Column(
                  spacing: Desk.inset,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: Desk.maxForm,
                            ),
                            child: DeskSearchField(
                              field: c.search,
                              label: t('Rechercher', 'Search'),
                              onChanged: c.type,
                              submit: c.submit,
                            ),
                          ),
                        ),
                        if (!kind.categories) const _Columns(),
                      ],
                    ),
                    if (c.invalidTarget)
                      DeskEmpty(
                        c.manage
                            ? t('Entrée introuvable', 'Entry not found')
                            : t('Accès refusé', 'Access denied'),
                        action: TextButton(
                          onPressed: c.dismiss,
                          child: Text(t('Fermer', 'Close')),
                        ),
                      ),
                    result(
                      context,
                      c,
                      (_) => rows.isEmpty
                          ? DeskPanel(
                              children: [
                                DeskEmpty(
                                  c.filtered
                                      ? t('Aucun résultat', 'No results')
                                      : _empty(context),
                                  icon: c.filtered
                                      ? Icons.search_off
                                      : Icons.list_alt_outlined,
                                  action: c.filtered
                                      ? TextButton(
                                          onPressed: c.clear,
                                          child: Text(
                                            t(
                                              'Effacer la recherche',
                                              'Clear search',
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              ],
                            )
                          : DeskPanel(
                              children: [
                                if (kind.categories)
                                  Text(
                                    t(
                                      rows.length == 1
                                          ? '1 résultat'
                                          : '${rows.length} résultats',
                                      rows.length == 1
                                          ? '1 result'
                                          : '${rows.length} results',
                                    ),
                                    style: context.type.labelMedium,
                                  ),
                                for (final row in rows) ...[
                                  if (row != rows.first)
                                    const Divider(height: 1),
                                  _CatalogRow(row),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (target != null) CatalogEditor(target),
      ],
    );
  }

  String _empty(BuildContext context) => switch (kind) {
    ReferenceCatalogKind.academicDisciplines => context.t(
      'Aucune discipline pour le moment',
      'No academic disciplines yet',
    ),
    ReferenceCatalogKind.placementStatuses => context.t(
      'Aucun statut pour le moment',
      'No placement statuses yet',
    ),
    ReferenceCatalogKind.staffRoles => context.t(
      'Aucun rôle pour le moment',
      'No staff roles yet',
    ),
    ReferenceCatalogKind.subjectCategories => context.t(
      'Aucune catégorie pour le moment',
      'No subject categories yet',
    ),
  };
}

class _Columns extends LView<ReferenceCatalogController> {
  const _Columns();
  @override
  Widget buildView(
    BuildContext context,
    ReferenceCatalogController controller,
  ) {
    final c = controller;
    final t = context.t;
    final showShort = c.showShort;
    final showStatus = c.showStatus;
    return PopupMenuButton<String>(
      tooltip: t('Colonnes', 'Columns'),
      icon: const Icon(Icons.view_column_outlined),
      onSelected: c.toggleColumn,
      itemBuilder: (_) => [
        CheckedPopupMenuItem(
          value: 'shortName',
          checked: showShort,
          child: Text(t('Nom court', 'Short name')),
        ),
        CheckedPopupMenuItem(
          value: 'status',
          checked: showStatus,
          child: Text(t('Statut', 'Status')),
        ),
        PopupMenuItem(value: 'reset', child: Text(t('Réinitialiser', 'Reset'))),
      ],
    );
  }
}

class _CatalogRow extends LView<ReferenceCatalogController> {
  const _CatalogRow(this.row);
  final CatalogEntry row;
  @override
  Widget buildView(
    BuildContext context,
    ReferenceCatalogController controller,
  ) {
    final c = controller;
    final t = context.t;
    final label = row.label(c.kind, context.labels);
    final status = c.showStatus
        ? DeskStatus(
            row.active ? t('Actif', 'Active') : t('Inactif', 'Inactive'),
            tone: row.active ? DeskTone.success : DeskTone.neutral,
          )
        : null;
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.micro,
      children: [
        Text(label, style: context.type.titleMedium),
        if (c.showShort && row.distinct)
          Text(
            row.shortName,
            style: context.type.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
      ],
    );
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) =>
                box.maxWidth < Desk.phone ||
                    MediaQuery.textScalerOf(context).scale(14) > 16
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.related,
                    children: [identity, ?status],
                  )
                : Row(
                    spacing: Desk.group,
                    children: [
                      Expanded(child: identity),
                      ?status,
                    ],
                  ),
          ),
        ),
        if (c.manage)
          PopupMenuButton<CatalogAction>(
            tooltip: t('Actions pour $label', 'Actions for $label'),
            onSelected: (action) => c.open(action, row),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: CatalogAction.edit,
                child: Text(t('Modifier', 'Edit')),
              ),
              PopupMenuItem(
                value: CatalogAction.delete,
                child: Text(
                  t('Supprimer', 'Delete'),
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
