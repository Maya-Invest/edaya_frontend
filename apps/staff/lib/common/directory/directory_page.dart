import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/common/directory/directory_toolbar.dart';
import 'package:edaya_staff/common/directory/directory_grid.dart';
import 'package:edaya_staff/common/profile/profile_panel.dart';
import 'package:edaya_staff/common/models/record.dart';

abstract class DirectoryPage<C extends DirectoryController>
    extends LScopedView<C> {
  const DirectoryPage({super.key});

  C createController(AppShellController shell);
  Widget? foreground(C controller) => null;
  Widget directory(C controller) => const DirectoryList();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<C>(() => createController(scope.find<AppShellController>()));
    scope.bindExisting<DirectoryController, C>();
  }

  @override
  Widget buildView(BuildContext context, C controller) {
    // Keep the list outside the panel observer. Only pointer, focus and
    // semantic access to the list changes during inspection.
    final list = directory(controller);
    return LBuilder(controller.panel, (panel) {
      final id = panel.id;
      final page = foreground(controller);
      final hidden = id != null || page != null;
      return Stack(
        fit: page == null ? StackFit.loose : StackFit.expand,
        children: [
          Offstage(
            offstage: page != null,
            child: ExcludeSemantics(
              excluding: hidden,
              child: ExcludeFocus(
                excluding: hidden,
                child: IgnorePointer(ignoring: hidden, child: list),
              ),
            ),
          ),
          if (page != null)
            Positioned.fill(child: page)
          else if (id != null) ...[
            ModalBarrier(
              color: context.colors.scrim.withValues(alpha: .32),
              onDismiss: controller.closeProfile,
              barrierSemanticsDismissible: false,
            ),
            ProfilePanel(panel.kind, id),
          ],
        ],
      );
    });
  }
}

class DirectoryList extends LView<DirectoryController> {
  const DirectoryList({super.key, this.primary, this.controls, this.actions});
  final Widget? primary, controls;
  final Widget Function(Json)? actions;

  @override
  Widget buildView(BuildContext context, DirectoryController controller) {
    final t = context.t;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (event) {
        controller.onScroll(event.depth, event.metrics);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (event) {
          controller.onScroll(event.depth, event.metrics);
          return false;
        },
        child: SingleChildScrollView(
          child: DeskPage(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [
                DirectoryToolbar(primary: primary),
                ?controls,
                result(
                  context,
                  controller,
                  (batch) => batch.records.isEmpty
                      ? DeskEmpty(
                          controller.query.fields.isEmpty
                              ? t('Aucune fiche', 'No records')
                              : t('Aucun résultat', 'No matches'),
                        )
                      : DirectoryGrid(actions: actions),
                  waiting: const _DirectoryLoading(),
                ),
                if (controller.refreshing)
                  LinearProgressIndicator(
                    semanticsLabel: t('Actualisation', 'Refreshing'),
                  )
                else if (controller.retainedRefreshFailed)
                  DeskGroup([
                    Text(t('Échec de l’actualisation.', 'Refresh failed.')),
                    TextButton(
                      onPressed: controller.retry,
                      child: Text(t('Réessayer', 'Retry')),
                    ),
                  ])
                else if (controller.pending)
                  const LinearProgressIndicator()
                else if (controller.failed)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: controller.append,
                      child: Text(t('Réessayer', 'Retry')),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectoryLoading extends StatelessWidget {
  const _DirectoryLoading();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: context.t('Chargement', 'Loading'),
    child: Column(
      spacing: Desk.group,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 4; i++)
          ColoredBox(
            color: context.colors.surfaceContainerLow,
            child: const SizedBox(height: Desk.target),
          ),
      ],
    ),
  );
}
