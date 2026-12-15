import 'package:flutter/material.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/router/destination.dart';

class DirectoryToolbar extends LView<DirectoryController> {
  const DirectoryToolbar({super.key});

  @override
  Widget buildView(BuildContext context, DirectoryController controller) {
    final t = context.t;
    final kind = controller.kind;
    final labels = controller.classes;
    final fields = controller.query.fields;
    final statuses = controller.statuses;
    final students = kind == Destination.students;
    final list = controller.showingList;
    final filters = controller.filterCount;
    final menu = PopupMenuButton<String>(
      icon: const Icon(Icons.swap_vert),
      tooltip: t('Options', 'Options'),
      onSelected: controller.chooseOption,
      itemBuilder: (_) => [
        if (students)
          PopupMenuItem(
            value: 'view',
            child: Text(list ? t('Tableau', 'Table') : t('Liste', 'List')),
          ),
        for (final sort in controller.sorts)
          CheckedPopupMenuItem(
            value: sort,
            checked: fields['sort'] == sort,
            child: Text(
              "${t('Trier par', 'Sort by')} ${sortLabel(context, sort)}${fields['sort'] == sort
                  ? fields['sortDir'] == 'desc'
                        ? ' ↓'
                        : ' ↑'
                  : ''}",
            ),
          ),
      ],
    );
    Widget facet(String key, String value, String label) => MenuItemButton(
      focusNode: key == 'status' && value == statuses.firstOrNull
          ? controller.firstFilter
          : null,
      closeOnActivate: false,
      onPressed: () => controller.toggle(key, value),
      leadingIcon: Icon(
        fields[key] == value
            ? Icons.check_box_outlined
            : Icons.check_box_outline_blank,
        size: Desk.icon,
      ),
      child: Semantics(checked: fields[key] == value, child: Text(label)),
    );
    final filter = MenuAnchor(
      controller: controller.menu,
      childFocusNode: controller.trigger,
      onOpen: controller.focusFilters,
      builder: (ctx, menu, _) => IconButton(
        focusNode: controller.trigger,
        tooltip: menu.isOpen ? null : "${t('Filtres', 'Filters')} ($filters)",
        icon: Badge(
          isLabelVisible: filters > 0,
          label: Text('$filters'),
          child: Icon(
            Icons.filter_list,
            semanticLabel: menu.isOpen
                ? t('Fermer les filtres', 'Close filters')
                : null,
          ),
        ),
        onPressed: controller.toggleFilters,
      ),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(Desk.inset),
          child: Text(t('Filtres', 'Filters'), style: context.type.titleMedium),
        ),
        for (final status in statuses)
          facet('status', status, context.status(status)),
        if (students && controller.classId == null)
          facet(
            'photoReview',
            'pending',
            t('Photos en attente', 'Pending portraits'),
          ),
        if (students && controller.classId == null && labels.isNotEmpty) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(Desk.inset),
            child: Text(t('Classe', 'Class'), style: context.type.titleMedium),
          ),
          for (final entry in labels.entries)
            facet('class', entry.key, entry.value),
        ],
        const Divider(height: 1),
        MenuItemButton(
          closeOnActivate: false,
          onPressed: controller.resetFilters,
          child: Text(t('Réinitialiser les filtres', 'Reset filters')),
        ),
      ],
    );
    final searchLabel = switch (kind) {
      Destination.students => t('Rechercher un élève', 'Search students'),
      Destination.staff => t('Rechercher un membre', 'Search staff'),
      Destination.teachers => t('Rechercher un enseignant', 'Search teachers'),
      _ => t('Rechercher un responsable', 'Search guardians'),
    };
    return LayoutBuilder(
      builder: (context, box) {
        final compact = Desk.stackFilters(
          box.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        return DeskGroup([
          SizedBox(
            width: compact ? box.maxWidth : Desk.search,
            child: DeskSearchField(
              field: controller.searchField,
              label: searchLabel,
              caption: MediaQuery.textScalerOf(context).scale(14) > 16
                  ? t('Recherche', 'Search')
                  : null,
              submit: controller.submit,
              onChanged: controller.search,
            ),
          ),
          if (statuses.isNotEmpty) filter,
          menu,
          if (fields.isNotEmpty)
            TextButton(
              onPressed: controller.reset,
              child: Text(t('Réinitialiser', 'Reset')),
            ),
        ]);
      },
    );
  }
}

String sortLabel(BuildContext context, String key) => switch (key) {
  'roster' => context.t('ordre du registre', 'roster order'),
  'name' => context.t('nom', 'name'),
  'class' => context.t('classe', 'class'),
  'role' => context.t('fonction', 'role'),
  'classes' => context.t('classes', 'classes'),
  'average' => context.t('moyenne', 'average'),
  'attendance' => context.t('présence', 'attendance'),
  'assignments' => context.t('affectations', 'assignments'),
  'relation' => context.t('lien', 'relationship'),
  'phone' => context.t('téléphone', 'phone'),
  'students' => context.t('élèves', 'students'),
  _ => context.t('statut', 'status'),
};
