import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_web_design/edaya.dart';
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
  const CatalogSiblings({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => CatalogSiblingsController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, CatalogSiblingsController controller) {
    final links = controller.links(context.labels);
    if (links.isEmpty) return const SizedBox.shrink();
    final label = context.t('Changer de liste', 'Switch list');
    return MenuAnchor(
      menuChildren: [
        for (final link in links.entries)
          MenuItemButton(
            onPressed: () => controller.open(link.key),
            child: Text(link.value),
          ),
      ],
      builder: (context, menu, _) => OutlinedButton.icon(
        onPressed: menu.isOpen ? menu.close : menu.open,
        icon: const Icon(Icons.unfold_more, size: Desk.icon),
        label: Text(label),
      ),
    );
  }
}
