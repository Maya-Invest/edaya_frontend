import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'generation/school_timetable_planner.dart';
import 'imports/import_page.dart';
import 'tools_controller.dart';

class ToolsPage extends LScopedView<ToolsController> {
  const ToolsPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ToolsController>(
    () => ToolsController(scope.find<AppShellController>()),
  );
  @override
  Widget buildView(BuildContext context, ToolsController controller) {
    final c = controller, t = context.t;
    final task = c.current;
    final assistant = switch (task?.task) {
      importTask => ImportPage(task!.batch, key: ValueKey(task.batch)),
      plannerTask => SchoolTimetablePlanner(work: work, close: c.close),
      _ => null,
    };
    Widget action(
      IconData icon,
      String title,
      String description,
      VoidCallback go,
    ) {
      return InkWell(
        onTap: go,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Desk.group),
          child: Row(
            spacing: Desk.inset,
            children: [
              Icon(icon, color: context.colors.primary),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.micro,
                  children: [
                    Text(title, style: context.type.titleMedium),
                    Text(
                      description,
                      style: context.type.bodyMedium?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: Desk.icon),
            ],
          ),
        ),
      );
    }

    return StaffLayers(
      dialog: assistant,
      assistant: true,
      onCancel: c.close,
      child: SingleChildScrollView(
        child: DeskPage(
          reading: true,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.imports) ...[
                action(
                  Icons.upload_file_outlined,
                  t('Importer des données', 'Import data'),
                  t(
                    'Préparez vos fichiers CSV ou XLSX et vérifiez les changements ligne par ligne.',
                    'Prepare CSV or XLSX files and review each change before importing.',
                  ),
                  c.openImport,
                ),
                const Divider(height: 1),
                action(
                  Icons.history,
                  t('Reprendre un import', 'Resume an import'),
                  t(
                    'Retrouvez les sessions, les résultats et les fichiers de correction.',
                    'Open saved sessions, track progress and download correction reports.',
                  ),
                  () => c.openImport(step: 'history'),
                ),
                const Divider(height: 1),
              ],
              if (c.timetable) ...[
                action(
                  Icons.calendar_month_outlined,
                  t('Planifier les emplois du temps', 'Plan timetables'),
                  t(
                    'Ajustez les volumes horaires et les créneaux des classes sélectionnées.',
                    'Set the teaching load and preferred periods for selected classes.',
                  ),
                  c.plan,
                ),
                const Divider(height: 1),
              ],
              if (c.checks)
                action(
                  Icons.fact_check_outlined,
                  t('Contrôles financiers', 'Finance checks'),
                  t(
                    'Comparez les soldes aux écritures et exportez les résultats.',
                    'Compare balances with ledger entries and export the results.',
                  ),
                  c.reconcile,
                ),
              if (!c.imports && !c.timetable && !c.checks)
                DeskEmpty(
                  t(
                    'Aucun outil disponible avec vos droits.',
                    'No tools available with your permissions.',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
