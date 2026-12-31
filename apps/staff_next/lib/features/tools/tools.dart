import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../app/shell.dart' show Gate;
import '../../core/scope.dart';
import '../shared/list_bench.dart' show PanelLink;
import 'finance_checks.dart';
import 'import_kind.dart';

/// One piece of heavy work the school does now and then.
enum Tool {
  imports(
    '/configuration/tools/imports',
    Icons.upload_file_outlined,
    ('Imports', 'Imports'),
    (
      'Bring in students, classes, bills or payments from Excel or CSV. Every row is checked first.',
      'Ajouter élèves, classes, factures ou paiements depuis Excel ou CSV. Chaque ligne est d’abord vérifiée.',
    ),
  ),
  timetables(
    '/configuration/tools/timetables',
    Icons.calendar_month_outlined,
    ('Make timetables', 'Créer les emplois du temps'),
    (
      'Place the lessons of many classes in the weekly grid at once.',
      'Placer en une fois les cours de plusieurs classes dans la grille horaire.',
    ),
  ),
  assignments(
    '/configuration/tools/teacher-assignments',
    Icons.assignment_ind_outlined,
    ('Who teaches what', 'Affectations des enseignants'),
    (
      'See and change the teacher of every subject in every class.',
      'Voir et modifier l’enseignant de chaque matière dans chaque classe.',
    ),
  ),
  checks(
    '/configuration/tools/finance-checks',
    Icons.fact_check_outlined,
    ('Finance checks', 'Contrôles financiers'),
    (
      'Compare every balance with the entries behind it.',
      'Comparer chaque solde aux écritures correspondantes.',
    ),
  );

  const Tool(this.path, this.icon, this.label, this.detail);
  final String path;
  final IconData icon;
  final Copy label, detail;

  bool opens(Workspace work) => switch (this) {
    imports => ImportKind.allowedFor(work).isNotEmpty,
    timetables => work.can('TIMETABLE_MANAGE') && work.yearId != null,
    assignments => Place.teachers.opens(work.can),
    checks => checksMoney(work),
  };
}

/// Some tools need a right over the whole school, which a page of the menu
/// does not know about.
class ToolGate extends StatelessWidget {
  const ToolGate(this.tool, {super.key, required this.child});
  final Tool tool;
  final Widget child;

  @override
  Widget build(BuildContext context) => Gate((_) => tool.opens(context.work), child: child);
}

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tools = [
      for (final tool in Tool.values)
        if (tool.opens(context.work)) tool,
    ];
    return Workbench(
      title: t('Tools', 'Outils'),
      scroll: true,
      body: tools.isEmpty
          ? EmptyState(
              icon: Icons.lock_outline,
              title: t('No tool with your access', 'Aucun outil avec vos droits'),
            )
          : Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Surface(
                  child: Column(
                    children: [
                      for (final tool in tools)
                        PanelLink(
                          icon: tool.icon,
                          label: t(tool.label.$1, tool.label.$2),
                          detail: t(tool.detail.$1, tool.detail.$2),
                          onTap: () => context.nav.open(tool.path),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
