import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'reference_catalog_service.dart';

class CatalogSiblingsController extends LevitController {
  CatalogSiblingsController(this.shell);
  final AppShellController shell;

  Iterable<String> get _allowed => WorkspaceNavigation.catalogs(
    shell.work.can,
  ).where((id) => id != shell.route.milestone?.id);

  Map<String, String> links(StaffLabels labels) => {
    for (final id in _allowed)
      id: id == 'R045'
          ? labels.t('Sanctions et récompenses', 'Sanctions and rewards')
          : ReferenceCatalogKind.values
                .firstWhere((kind) => kind.id == id)
                .title(labels),
  };

  void open(String id) {
    if (!shell.current || !_allowed.contains(id)) {
      return;
    }
    final route = WorkspaceNavigation.routes.firstWhere(
      (item) => item.id == id,
    );
    if (route.allows(shell.work.can)) {
      shell.router.open(Uri(path: route.pattern));
    }
  }
}

class CatalogSiblings extends LScopedView<CatalogSiblingsController> {
  const CatalogSiblings({
    super.key,
    required this.commands,
    this.checked = const {},
  });
  final Map<String, VoidCallback> commands;
  final Set<String> checked;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => CatalogSiblingsController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, CatalogSiblingsController controller) {
    final links = controller.links(context.labels);
    return MenuAnchor(
      menuChildren: [
        for (final item in commands.entries)
          MenuItemButton(
            onPressed: item.value,
            leadingIcon: checked.contains(item.key)
                ? const Icon(Icons.check)
                : null,
            child: Text(item.key),
          ),
        if (links.isNotEmpty)
          SubmenuButton(
            menuChildren: [
              for (final link in links.entries)
                MenuItemButton(
                  onPressed: () => controller.open(link.key),
                  child: Text(link.value),
                ),
            ],
            child: Text(context.t('Changer de liste', 'Switch list')),
          ),
      ],
      builder: (context, menu, _) => IconButton(
        onPressed: menu.isOpen ? menu.close : menu.open,
        icon: const Icon(Icons.more_horiz),
        tooltip: context.t('Actions du tableau', 'Table actions'),
      ),
    );
  }
}
