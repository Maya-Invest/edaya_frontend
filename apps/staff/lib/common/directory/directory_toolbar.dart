import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

class DirectoryToolbar extends LView<DirectoryController> {
  const DirectoryToolbar({super.key, this.primary});
  final Widget? primary;

  @override
  Widget buildView(BuildContext context, DirectoryController controller) {
    final t = context.t;
    final fields = controller.query.fields;
    final classes = controller.classes;
    final statuses = controller.statuses;
    final searchLabel = switch (controller.kind) {
      Destination.students => t('Rechercher un élève', 'Search students'),
      Destination.staff => t('Rechercher un membre', 'Search staff'),
      Destination.teachers => t('Rechercher un enseignant', 'Search teachers'),
      _ => t('Rechercher un responsable', 'Search guardians'),
    };
    final batch = controller.data;
    final loaded = batch?.records.length;
    final total = batch?.total;
    return DeskCollectionToolbar(
      search: DeskSearchField(
        field: controller.searchField,
        label: searchLabel,
        caption: MediaQuery.textScalerOf(context).scale(14) > 16
            ? t('Recherche', 'Search')
            : null,
        submit: controller.submit,
        onChanged: controller.search,
      ),
      primary: primary,
      reset: controller.additionalFilterCount > 0
          ? controller.resetFilters
          : null,
      resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
      filter: statuses.isNotEmpty || controller.schoolStudents
          ? DeskFilterMenu(
              label: t('Filtrer', 'Filter'),
              controller: controller.menu,
              focusNode: controller.trigger,
              onOpen: controller.focusFilters,
              active: controller.additionalFilterCount,
              children: [
                DeskFilterChoice(
                  focusNode: controller.firstFilter,
                  label: t('Statut', 'Status'),
                  values: {
                    '': t('Tous les statuts', 'All statuses'),
                    for (final status in statuses)
                      status: context.status(status),
                  },
                  value: fields['status'] ?? '',
                  onChanged: controller.filterByStatus,
                ),
                if (controller.schoolStudents &&
                    (classes.isNotEmpty || fields.containsKey('class')))
                  DeskFilterChoice(
                    label: t('Classe', 'Class'),
                    values: {
                      '': t('Toutes les classes', 'All classes'),
                      ...classes,
                    },
                    value: fields['class'] ?? '',
                    onChanged: controller.filterByClass,
                  ),
                if (controller.schoolStudents)
                  MenuItemButton(
                    closeOnActivate: false,
                    onPressed: () =>
                        controller.toggle('photoReview', 'pending'),
                    leadingIcon: Icon(
                      controller.pendingPortraits
                          ? Icons.check_box_outlined
                          : Icons.check_box_outline_blank,
                      size: Desk.icon,
                    ),
                    child: Semantics(
                      checked: controller.pendingPortraits,
                      child: Text(t('Photos en attente', 'Pending portraits')),
                    ),
                  ),
              ],
            )
          : null,
      summary: batch == null
          ? null
          : loaded != total
          ? t('$loaded sur $total', '$loaded of $total')
          : loaded == 1
          ? t('1 fiche', '1 record')
          : t('$loaded fiches', '$loaded records'),
      menu: const DirectoryActionsMenu(),
    );
  }
}
